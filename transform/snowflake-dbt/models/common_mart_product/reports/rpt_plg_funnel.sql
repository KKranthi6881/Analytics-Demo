{{
    config(
        tags=["product", "mnpi_exception"],
        materialized = "table",
        snowflake_warehouse=generate_warehouse_name('XL')
    )
}}

WITH 
daves_sm AS 
(
WITH first_subscription AS (

SELECT
    dim_installation_id,
    ping_created_date_month,
    ping_product_tier,
    latest_subscription_id
FROM {{ ref('mart_ping_instance_metric') }}
WHERE is_last_ping_of_week = TRUE
    AND is_umau = TRUE
    AND is_internal = FALSE
    AND is_paid_subscription = TRUE
    AND latest_subscription_id IS NOT NULL
    AND is_trial = FALSE
QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_date_month) = 1

), first_ping_edition AS (

SELECT
    dim_installation_id,
    ping_edition_product_tier,
    ping_edition AS first_ping_edition
FROM {{ ref('mart_ping_instance') }}
--WHERE is_umau = TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_at ASC) = 1

), first_subscription_and_arr AS (

SELECT DISTINCT
    first_subscription.*,
    product_tier_name,
    mart_arr.dim_subscription_id,
    is_landed_arr_first_order
FROM first_subscription
INNER JOIN {{ ref('mart_arr') }}
ON latest_subscription_id = dim_subscription_id
AND is_licensed_user_base_product = TRUE
AND subscription_sales_type = 'Self-Service'
--AND ping_created_date_month = arr_month
AND LOWER(SPLIT_PART(product_tier_name,' - ',2)) = LOWER(ping_product_tier)

), first_week AS (


SELECT
    mart_ping_instance_metric.dim_installation_id,
    dim_crm_account_id,
    ping_deployment_type,
    first_ping_edition,
    MAX(IFF(is_landed_arr_first_order = TRUE, mart_ping_instance_metric.dim_installation_id,NULL))            AS is_landed_first_order,
    MAX(parent_crm_account_sales_segment)                                           AS sales_segment,
    MIN(IFF(is_paid_subscription = TRUE, ping_created_date_week,NULL))              AS first_paid_week,
    MIN(IFF(mart_ping_instance_metric.is_paid_subscription = FALSE AND is_trial = FALSE, ping_created_date_week,NULL))         AS first_free_week,
    MIN(IFF(is_trial = TRUE, ping_created_date_week,NULL))                          AS first_trial_week,
    MIN(ping_created_date_week) AS first_ping_week
FROM {{ ref('mart_ping_instance_metric') }}
INNER JOIN first_ping_edition
    ON first_ping_edition.dim_installation_id = mart_ping_instance_metric.dim_installation_id
LEFT JOIN first_subscription_and_arr
    ON first_subscription_and_arr.dim_installation_id = mart_ping_instance_metric.dim_installation_id
WHERE is_last_ping_of_week = TRUE
    AND is_umau = TRUE
    AND is_internal = FALSE
GROUP BY ALL

--Join in MART ARR

), team_activation_prep_sm AS (
SELECT
first_week.dim_installation_id,
COUNT(DISTINCT IFF(ping.metric_value > 0, ping.stage_name,NULL)) AS stages_adopted,
MAX(IFNULL(umau_value,0) >= 3) AS umau_over_3
FROM first_week 
LEFT JOIN {{ ref('mart_ping_instance_metric') }} ping
    ON ping.dim_installation_id = first_week.dim_installation_id
    AND DATEDIFF('day',first_ping_week,ping_created_date_week) BETWEEN 0 AND 14
    AND ping.is_last_ping_of_week = TRUE
    AND ((ping.is_smau = TRUE AND ping.stage_name IN ('verify','plan')) OR (ping.metrics_path = 'usage_activity_by_stage_monthly.create.merge_requests'))
    AND ping.is_internal = FALSE
    AND ping.is_paid_subscription = FALSE
    --AND ping.is_trial = FALSE -- DOUBLE CHECK? Can activate while off trial

GROUP BY ALL 
), team_activation_mapper AS (
SELECT
t.dim_installation_id,
MAX(CASE 
    WHEN umau_over_3 = TRUE THEN TRUE
    WHEN stages_adopted >= 1 THEN TRUE
    ELSE FALSE END) AS has_team_activation
FROM
team_activation_prep_sm t
GROUP BY ALL
)

SELECT 
first_week.*,
team_activation_mapper.has_team_activation

FROM first_week 
LEFT JOIN team_activation_mapper ON team_activation_mapper.dim_installation_id = first_week.dim_installation_id

), dotcom_prep AS (
SELECT
o.ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
o.namespace_type AS user_group_or_ping_edition,
o.first_trial_start_date,
o.namespace_created_date AS created_date,
o.namespace_contains_valuable_signup,
o.has_team_activation,
CASE WHEN o.first_trial_type IN (1, 5) THEN 'Trial' ELSE 'Free' END AS source_type,
'GitLab.com' AS deployment_type,
FROM
{{ ref('rpt_namespace_onboarding') }} o
WHERE 
  IFNULL(is_deleted, FALSE) = FALSE --namespace not deleted
  AND (first_paid_subscription_start_date >= namespace_created_date --namespace converted on/after creation date
    OR first_paid_subscription_start_date IS NULL) --or namespace did not convert
  AND (first_trial_type IN (1, 5) --Ultimate trial from free namespace
    OR first_trial_type IS NULL) --or namespace did not trial
), not_dotcom AS (
SELECT
d.dim_installation_id::VARCHAR AS product_entity_id,
d.FIRST_PING_EDITION AS user_group_or_ping_edition,
d.first_trial_week AS first_trial_start_date,
d.first_ping_week AS created_date,
--d.first_edition,
--d.is_landed_first_order,
--d.sales_segment,
--d.first_paid_week,
NULL AS namespace_contains_valuable_signup,
d.has_team_activation,
CASE WHEN first_trial_week IS NOT NULL THEN 'Trial' ELSE 'Free' END AS source_type,
d.ping_deployment_type
FROM
daves_sm d
), prep_unify AS (
SELECT
*
FROM
not_dotcom 
WHERE
ping_deployment_type = 'Self-Managed'
UNION ALL 
SELECT
*
FROM
dotcom_prep
), dedup AS (
SELECT
p.product_entity_id,
p.user_group_or_ping_edition,
COALESCE(p.first_trial_start_date,p.created_date) AS date_day, -- intention of this is to have one column for reporting that will defaul to fo_month, trial then created as that seems to be consistent grain wanted.
p.first_trial_start_date,
p.created_date,
MAX(p.namespace_contains_valuable_signup) AS namepsace_contains_valuable_signup,
MAX(p.has_team_activation) AS has_team_activation,
MAX(CASE WHEN SOURCE_TYPE = 'Trial' THEN 1 ELSE 0 END) AS Trialed,
p.ping_deployment_type AS deployment_type
FROM
prep_unify p 
GROUP BY ALL 
), data AS (
SELECT
--f.* EXCLUDE (product_entity_id,dim_crm_account_id),
d.* EXCLUDE trialed,
CASE WHEN d.trialed = 1 THEN 'Trial' ELSE 'Free' END AS source_type
FROM
dedup d
--JOIN {{ ref('dim_date') }} dd ON dd.date_day = d.created_date
--LEFT JOIN fo_mapper f ON f.product_entity_id = d.product_entity_id
WHERE
DATE_TRUNC(MONTH,d.date_day) > DATEADD(MONTH,-36,CURRENT_DATE)

)

SELECT
*
FROM
data d
