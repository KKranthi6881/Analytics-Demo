{{
    config(
        tags=["product", "mnpi_exception"],
        materialized = "table"
    )
}}

{{ simple_cte([
    ('mart_ping_instance_metric', 'mart_ping_instance_metric'),
    ('mart_ping_instance', 'mart_ping_instance'),
    ('mart_arr', 'mart_arr'),
    ('dim_license', 'dim_license'),
    ('rpt_namespace_onboarding', 'rpt_namespace_onboarding')
]) }}

, first_ping_edition AS (

  SELECT
    dim_installation_id,
    ping_edition_product_tier,
    ping_edition AS first_ping_edition
  FROM mart_ping_instance
  QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_at ASC) = 1

), first_subscription AS (

  SELECT
    dim_installation_id,
    ping_created_date_month,
    ping_product_tier,
    latest_subscription_id
  FROM mart_ping_instance_metric
  WHERE is_last_ping_of_week = TRUE
    AND is_umau = TRUE
    AND is_internal = FALSE
    AND is_paid_subscription = TRUE
    AND latest_subscription_id IS NOT NULL
    AND is_trial = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_date_month) = 1

), first_subscription_and_arr AS (

  SELECT DISTINCT
    first_subscription.dim_installation_id,
    first_subscription.ping_created_date_month,
    first_subscription.ping_product_tier,
    first_subscription.latest_subscription_id,
    mart_arr.product_tier_name,
    mart_arr.dim_subscription_id,
    mart_arr.is_landed_arr_first_order
  FROM first_subscription
  INNER JOIN mart_arr
    ON first_subscription.latest_subscription_id = mart_arr.dim_subscription_id
    AND mart_arr.is_licensed_user_base_product = TRUE
    AND mart_arr.subscription_sales_type = 'Self-Service'
    AND LOWER(SPLIT_PART(mart_arr.product_tier_name, ' - ', 2)) = LOWER(first_subscription.ping_product_tier)

), first_week AS (

  SELECT
    mart_ping.dim_installation_id,
    mart_ping.ping_deployment_type,
    first_ping_edition.first_ping_edition,
    MAX(IFF(first_subscription_and_arr.is_landed_arr_first_order = TRUE, mart_ping.dim_installation_id, NULL)) AS is_landed_first_order,
    MAX(mart_ping.parent_crm_account_sales_segment) AS sales_segment,
    MIN(IFF(mart_ping.is_paid_subscription = TRUE, mart_ping.ping_created_date_week, NULL)) AS first_paid_week,
    MIN(IFF(mart_ping.is_paid_subscription = FALSE AND mart_ping.is_trial = FALSE, mart_ping.ping_created_date_week, NULL)) AS first_free_week,
    MIN(IFF(mart_ping.is_trial = TRUE, mart_ping.ping_created_date_week, NULL)) AS first_trial_week,
    MIN(mart_ping.ping_created_date_week) AS first_ping_week
  FROM mart_ping_instance_metric AS mart_ping
  INNER JOIN first_ping_edition
    ON first_ping_edition.dim_installation_id = mart_ping.dim_installation_id
  LEFT JOIN first_subscription_and_arr
    ON first_subscription_and_arr.dim_installation_id = mart_ping.dim_installation_id
  WHERE mart_ping.is_last_ping_of_week = TRUE
    AND mart_ping.is_umau = TRUE
    AND mart_ping.is_internal = FALSE
  GROUP BY 1, 2, 3

), team_activation_prep_sm AS (

  SELECT
    first_week.dim_installation_id,
    COUNT(DISTINCT IFF(ping.metric_value > 0, ping.stage_name, NULL)) AS stages_adopted,
    MAX(IFNULL(ping.umau_value, 0) >= 3) AS umau_over_3
  FROM first_week 
  LEFT JOIN mart_ping_instance_metric AS ping
    ON ping.dim_installation_id = first_week.dim_installation_id
    AND DATEDIFF('day', first_week.first_ping_week, ping.ping_created_date_week) BETWEEN 0 AND 14
    AND ping.is_last_ping_of_week = TRUE
    AND ((ping.is_smau = TRUE AND ping.stage_name IN ('verify', 'plan')) OR (ping.metrics_path = 'usage_activity_by_stage_monthly.create.merge_requests'))
    AND ping.is_internal = FALSE
    AND ping.is_paid_subscription = FALSE
  GROUP BY 1

), team_activation_mapper AS (

  SELECT
    team_activation_prep.dim_installation_id,
    MAX(CASE 
      WHEN team_activation_prep.umau_over_3 = TRUE THEN TRUE
      WHEN team_activation_prep.stages_adopted >= 1 THEN TRUE
      ELSE FALSE 
    END) AS has_team_activation
  FROM team_activation_prep_sm AS team_activation_prep
  GROUP BY 1

), license_prep_sm AS (

  SELECT DISTINCT
    mart_ping_instance.dim_installation_id,
    mart_ping_instance.dim_license_id,
    dim_license.email_domain_classification,
    IFF(dim_license.email_domain_classification IS NULL, TRUE, FALSE) AS licensee_is_valuable_signup --NULL means business email domain/valuable signup
  FROM mart_ping_instance
  JOIN dim_license
    ON mart_ping_instance.dim_license_id = dim_license.dim_license_id

), valuable_signup_sm AS (

  SELECT
    license_prep_sm.dim_installation_id,
    MAX(licensee_is_valuable_signup) AS installation_contains_valuable_signup
  FROM license_prep_sm
  GROUP BY 1

), dotcom_prep AS (

  SELECT
    onboarding.ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    onboarding.ultimate_parent_namespace_id,
    NULL AS dim_installation_id,
    onboarding.namespace_type AS namespace_type_or_ping_edition,
    CASE
      WHEN onboarding.first_trial_type IN (1, 5) THEN onboarding.first_trial_start_date --only count trials from Free namespaces
    END AS first_trial_start_date, 
    onboarding.namespace_created_date AS created_date,
    onboarding.namespace_contains_valuable_signup AS product_entity_contains_valuable_signup,
    onboarding.has_team_activation,
    CASE 
      WHEN onboarding.first_trial_type IN (1, 5) THEN 'Trial' --only count trials from Free namespaces
      ELSE 'Free' 
    END AS source_type,
    'GitLab.com' AS deployment_type
  FROM rpt_namespace_onboarding AS onboarding
  WHERE IFNULL(onboarding.is_deleted, FALSE) = FALSE
    AND (onboarding.first_paid_subscription_start_date >= onboarding.namespace_created_date
      OR onboarding.first_paid_subscription_start_date IS NULL)

), not_dotcom AS (

  SELECT 
    first_week.dim_installation_id::VARCHAR AS product_entity_id,
    NULL AS ultimate_parent_namespace_id,
    first_week.dim_installation_id,
    first_week.first_ping_edition AS namespace_type_or_ping_edition,
    CASE
      WHEN first_week.first_trial_week < first_week.first_paid_week THEN first_week.first_trial_week --trial occurred prior to paid subscription (Free installation)
      WHEN first_week.first_paid_week IS NULL THEN first_week.first_trial_week --no paid subscription (Free installation)
    END AS first_trial_start_date, --only count trials from Free installations
    first_week.first_ping_week AS created_date,
    valuable_signup_sm.installation_contains_valuable_signup AS product_entity_contains_valuable_signup,
    team_activation_mapper.has_team_activation,
    CASE 
      WHEN first_week.first_trial_week < first_week.first_paid_week THEN 'Trial' --trial occurred prior to a paid subscription (Free installation)
      WHEN first_week.first_trial_week IS NOT NULL AND first_week.first_paid_week IS NULL THEN 'Trial' --no paid subscription (Free installation)
      ELSE 'Free' 
    END AS source_type,
    first_week.ping_deployment_type AS deployment_type
  FROM first_week 
  LEFT JOIN team_activation_mapper 
    ON team_activation_mapper.dim_installation_id = first_week.dim_installation_id
  LEFT JOIN valuable_signup_sm
    ON first_week.dim_installation_id = valuable_signup_sm.dim_installation_id

), prep_unify AS (

  SELECT
    not_dotcom.product_entity_id,
    not_dotcom.ultimate_parent_namespace_id,
    not_dotcom.dim_installation_id,
    not_dotcom.namespace_type_or_ping_edition,
    COALESCE(not_dotcom.first_trial_start_date, not_dotcom.created_date) AS date_day,
    not_dotcom.first_trial_start_date,
    not_dotcom.created_date,
    not_dotcom.product_entity_contains_valuable_signup,
    not_dotcom.has_team_activation,
    not_dotcom.source_type,
    not_dotcom.deployment_type
  FROM not_dotcom 
  WHERE not_dotcom.deployment_type = 'Self-Managed'
  
  UNION ALL 
  
  SELECT
    dotcom_prep.product_entity_id,
    dotcom_prep.ultimate_parent_namespace_id,
    dotcom_prep.dim_installation_id,
    dotcom_prep.namespace_type_or_ping_edition,
    COALESCE(dotcom_prep.first_trial_start_date, dotcom_prep.created_date) AS date_day,
    dotcom_prep.first_trial_start_date,
    dotcom_prep.created_date,
    dotcom_prep.product_entity_contains_valuable_signup,
    dotcom_prep.has_team_activation,
    dotcom_prep.source_type,
    dotcom_prep.deployment_type
  FROM dotcom_prep

)

SELECT *
FROM prep_unify
