{{
  config(
    materialized='table'
  )
}}

{{ simple_cte([
    ('prep_charge_mrr_daily', 'prep_charge_mrr_daily_with_namespace_and_installation'),
    ('map_namespace_subscription_product', 'map_namespace_subscription_product'),
    ('map_installation_subscription_product','map_installation_subscription_product'),
    ('prep_product_detail', 'prep_product_detail'),
    ('prep_seat_link_installation_daily', 'prep_seat_link_installation_daily'),
    ('fct_ping_instance', 'fct_ping_instance'),
    ('gitlab_dotcom_subscription_add_on_purchases_snapshots_base', 'gitlab_dotcom_subscription_add_on_purchases_snapshots_base'),
    ('gitlab_dotcom_subscription_user_add_on_assignment_versions', 'gitlab_dotcom_subscription_user_add_on_assignment_versions_source'),
    ('gitlab_dotcom_subscription_user_add_on_assignments', 'gitlab_dotcom_subscription_user_add_on_assignments_source'),
    ('gitlab_dotcom_memberships', 'gitlab_dotcom_memberships'),
    ('dim_date', 'dim_date'),
    ('prep_subscription', 'prep_subscription'),
    ('customers_db_trials', 'customers_db_trials'),
    ('prep_namespace', 'prep_namespace'),
    ('prep_namespace_order_trial', 'prep_namespace_order_trial'),
    ('prep_trial', 'prep_trial'),
    ('customers_db_license_seat_links_source', 'customers_db_license_seat_links_source'),
    ('prep_order', 'prep_order'),
    ('prep_host', 'prep_host'), 
    ('prep_add_on_assignment_license_billable_user', 'prep_add_on_assignment_license_billable_user')

])}},

zuora_base AS (

-- Only licence users are avaiable from zuora

  SELECT
    prep_charge_mrr_daily.date_actual::DATE                                                                                                            AS report_date,
    prep_charge_mrr_daily.dim_subscription_id,
    prep_subscription.dim_subscription_id_original,
    prep_charge_mrr_daily.dim_namespace_id::INT                                                                                                        AS dim_namespace_id,
    prep_charge_mrr_daily.dim_installation_id::VARCHAR                                                                                                 AS dim_installation_id,
    prep_product_detail.assignable_feature_set,
    SUM(prep_charge_mrr_daily.quantity)                                                                                                                AS license_users
  FROM prep_charge_mrr_daily
  INNER JOIN prep_product_detail
    ON prep_charge_mrr_daily.dim_product_detail_id = prep_product_detail.dim_product_detail_id
  LEFT JOIN prep_subscription
    ON prep_charge_mrr_daily.dim_subscription_id = prep_subscription.dim_subscription_id
  WHERE prep_product_detail.is_licensed_user = TRUE
    AND (
        prep_charge_mrr_daily.dim_namespace_id IS NOT NULL 
          OR prep_charge_mrr_daily.dim_installation_id IS NOT NULL
        ) -- Exclude records where either of the dim_namespace_id or dim_installation_id are null
  GROUP BY ALL

), seat_link AS (

    SELECT
      md5(cast(coalesce(cast(prep_host.dim_host_id as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(customers_db_license_seat_links_source.uuid as TEXT), '_dbt_utils_surrogate_key_null_') as TEXT))      AS dim_installation_id,
      customers_db_license_seat_links_source.zuora_subscription_id                                                         AS dim_subscription_id,
      customers_db_license_seat_links_source.zuora_subscription_name                                                       AS subscription_name,
      prep_subscription.dim_subscription_id_original,
      customers_db_license_seat_links_source.hostname                                                                      AS host_name,
      prep_host.dim_host_id,
      customers_db_license_seat_links_source.uuid                                                                          AS dim_instance_id,
      COALESCE(prep_product_detail.dim_product_tier_id, MD5(-1))                                                           AS dim_product_tier_id,
      prep_product_detail.product_delivery_type,
      prep_product_detail.product_deployment_type,
      prep_product_detail.assignable_feature_set,
      customers_db_license_seat_links_source.report_date,
      customers_db_license_seat_links_source.created_at,
      customers_db_license_seat_links_source.updated_at,
      customers_db_license_seat_links_source.active_user_count,
      customers_db_license_seat_links_source.license_user_count,
      customers_db_license_seat_links_source.max_historical_user_count,
      customers_db_license_seat_links_source.add_on_metrics_user_count
    FROM customers_db_license_seat_links_source
    INNER JOIN prep_order
      ON customers_db_license_seat_links_source.order_id = prep_order.internal_order_id
    LEFT JOIN prep_host
      ON customers_db_license_seat_links_source.hostname = prep_host.host_name
    LEFT OUTER JOIN prep_product_detail
      ON prep_order.product_rate_plan_id = prep_product_detail.product_rate_plan_id
    LEFT JOIN prep_subscription
      ON customers_db_license_seat_links_source.zuora_subscription_id = prep_subscription.dim_subscription_id
    WHERE prep_host.dim_host_id IS NOT NULL AND customers_db_license_seat_links_source.uuid IS NOT NULL

), add_on_records AS (

  SELECT
    seat_link.dim_installation_id,
    seat_link.dim_subscription_id,
    seat_link.dim_subscription_id_original,
    seat_link.subscription_name,
    seat_link.host_name,
    seat_link.dim_host_id,
    seat_link.dim_instance_id,
    seat_link.dim_product_tier_id,
    seat_link.product_delivery_type,
    seat_link.product_deployment_type,
    seat_link.report_date,
    seat_link.created_at,
    seat_link.updated_at,
    CASE 
      WHEN TRIM(unnest.value['add_on_type'], '"') = 'code_suggestions'
        THEN 'Duo Pro'
      WHEN TRIM(unnest.value['add_on_type'], '"') = 'duo_enterprise'
        THEN 'Duo Enterprise'
       WHEN TRIM(unnest.value['add_on_type'], '"') = 'duo_amazon_q'
        THEN 'Duo with Amazon Q'
      ELSE TRIM(unnest.value['add_on_type'], '"')
    END                                                                 AS assignable_feature_set,
    unnest.value['assigned_seats']                                      AS active_user_count,
    unnest.value['purchased_seats']                                     AS license_user_count,
    NULL                                                                AS max_historical_user_count
  FROM seat_link
  LEFT JOIN LATERAL FLATTEN(INPUT => PARSE_JSON(seat_link.add_on_metrics_user_count), OUTER => FALSE) AS unnest

), base_tier_records AS (

  SELECT
    dim_installation_id,
    dim_subscription_id,
    dim_subscription_id_original,
    subscription_name,
    host_name,
    dim_host_id,
    dim_instance_id,
    dim_product_tier_id,
    product_delivery_type,
    product_deployment_type,
    report_date,
    created_at,
    updated_at,
    'GitLab'                AS assignable_feature_set,
    active_user_count,
    license_user_count,
    max_historical_user_count
  FROM seat_link

), unioned_seat_link AS (

  SELECT *
  FROM base_tier_records
  UNION ALL
  SELECT *
  FROM add_on_records

), seat_link_base AS (

  SELECT
    report_date,
    dim_installation_id,
    dim_subscription_id,
    dim_subscription_id_original,
    assignable_feature_set,
    license_user_count        AS license_users,
    active_user_count         AS billable_users
  FROM unioned_seat_link
  QUALIFY ROW_NUMBER() OVER (PARTITION BY report_date, dim_installation_id, assignable_feature_set ORDER BY updated_at DESC, active_user_count DESC) = 1


),

most_recent_installation_ping AS (

  SELECT 
    fct_ping_instance.*,
    prep_subscription.dim_subscription_id_original
  FROM fct_ping_instance
  LEFT JOIN prep_subscription
    ON fct_ping_instance.dim_subscription_id = prep_subscription.dim_subscription_id
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      ping_created_at::DATE,
      dim_installation_id
    ORDER BY ping_created_at DESC
  ) = 1

),

service_ping_base AS (

  SELECT
    ping_created_at::DATE                    AS report_date,
    dim_subscription_id,
    dim_subscription_id_original,
    dim_installation_id,
    'Duo Enterprise'                         AS assignable_feature_set,
    duo_enterprise_purchased_seats           AS license_users,
    duo_enterprise_assigned_seats            AS billable_users
  FROM most_recent_installation_ping
  WHERE dim_installation_id IS NOT NULL
    AND (
      duo_enterprise_purchased_seats IS NOT NULL
      OR duo_enterprise_assigned_seats IS NOT NULL
    )

  UNION ALL

  SELECT
    ping_created_at::DATE                    AS report_date,
    dim_subscription_id,
    dim_subscription_id_original,
    dim_installation_id,
    'Duo Pro'                                AS assignable_feature_set,
    duo_pro_purchased_seats                  AS license_users,
    duo_pro_assigned_seats                   AS billable_users
  FROM most_recent_installation_ping
  WHERE dim_installation_id IS NOT NULL
    AND (
      duo_pro_purchased_seats IS NOT NULL
      OR duo_pro_assigned_seats IS NOT NULL
    )

  UNION ALL

  SELECT
    ping_created_at::DATE                    AS report_date,
    dim_subscription_id,
    dim_subscription_id_original,
    dim_installation_id,
    'Duo with Amazon Q'                      AS assignable_feature_set,
    duo_pro_purchased_seats                  AS license_users,
    duo_pro_assigned_seats                   AS billable_users
  FROM most_recent_installation_ping
  WHERE dim_installation_id IS NOT NULL
    AND (
      duo_amazon_q_purchased_seats IS NOT NULL
      OR duo_amazon_q_assigned_seats IS NOT NULL
    )

  UNION ALL

  SELECT
    ping_created_at::DATE                    AS report_date,
    dim_subscription_id,
    dim_subscription_id_original,
    dim_installation_id,
    'GitLab'                                 AS assignable_feature_set,
    license_user_count                       AS license_users,
    license_billable_users                   AS billable_users
  FROM most_recent_installation_ping
  WHERE dim_installation_id IS NOT NULL
    AND (
      license_billable_users IS NOT NULL
      OR license_user_count IS NOT NULL
    )

),

dotcom_assignment_base AS (

  SELECT *
  FROM prep_add_on_assignment_license_billable_user

),

dotcom_duo_trials AS (

  SELECT DISTINCT
    prep_namespace.dim_namespace_id,
    CASE
      WHEN prep_namespace_order_trial.trial_type = 2
        THEN 'GitLab Duo Pro'
      WHEN prep_namespace_order_trial.trial_type IN (3,5,6)
        THEN 'GitLab Duo Enterprise'
    END                                                               AS product_category,
    prep_namespace_order_trial.order_start_date                       AS trial_start_date,
    MAX(prep_trial.trial_end_date)                                    AS trial_end_date
  FROM prep_namespace_order_trial
  LEFT JOIN prep_trial
    ON prep_namespace_order_trial.dim_namespace_id = prep_trial.dim_namespace_id
    AND prep_namespace_order_trial.order_start_date = prep_trial.trial_start_date
    AND prep_trial.product_rate_plan_id LIKE '%duo%'
  INNER JOIN prep_namespace
    ON prep_namespace_order_trial.dim_namespace_id = prep_namespace.dim_namespace_id
  WHERE prep_namespace.namespace_creator_is_blocked = FALSE 
    AND prep_namespace.namespace_is_ultimate_parent = TRUE
  GROUP BY ALL

),

sm_dedicated_duo_trials AS (

  SELECT DISTINCT
    map_installation_subscription_product.dim_installation_id::VARCHAR                            AS dim_installation_id,
    map_installation_subscription_product.dim_subscription_id,
    TRIM(SPLIT_PART(SPLIT_PART(prep_product_detail.product_rate_plan_category, '(', 1), '- ', 2)) AS product_category,
    customers_db_trials.start_date::DATE                                                          AS trial_start_date,
    customers_db_trials.end_date::DATE                                                            AS trial_end_date,
  FROM customers_db_trials
  LEFT JOIN prep_product_detail
    ON customers_db_trials.product_rate_plan_id = prep_product_detail.product_rate_plan_id
  LEFT JOIN prep_subscription
    ON customers_db_trials.subscription_name = prep_subscription.subscription_name
     AND prep_subscription.subscription_version = 1
  INNER JOIN map_installation_subscription_product
    ON prep_subscription.dim_subscription_id_original = map_installation_subscription_product.dim_subscription_id_original
      AND map_installation_subscription_product.date_actual BETWEEN customers_db_trials.start_date AND customers_db_trials.end_date

),

joined AS (

  SELECT DISTINCT
    COALESCE(
      zuora_base.report_date,
      dotcom_assignment_base.report_date,
      seat_link_base.report_date,
      service_ping_base.report_date
    )::DATE                                                                    AS report_date,

    COALESCE(
      zuora_base.dim_installation_id,
      seat_link_base.dim_installation_id,
      service_ping_base.dim_installation_id
    )::VARCHAR                                                                 AS dim_installation_id,

    COALESCE(
      zuora_base.dim_namespace_id,
      dotcom_assignment_base.dim_namespace_id
    )::INT                                                                     AS dim_namespace_id,

    COALESCE(
      zuora_base.dim_subscription_id,
      seat_link_base.dim_subscription_id,
      service_ping_base.dim_subscription_id,
      dotcom_assignment_base.dim_subscription_id
    )::VARCHAR                                                                 AS dim_subscription_id,

    -- License Users
    COALESCE(
      zuora_base.license_users,
      dotcom_assignment_base.license_users,
      service_ping_base.license_users,
      seat_link_base.license_users
    )::INT                                                                     AS license_users,

    -- Billable Users
    COALESCE(
      dotcom_assignment_base.billable_users,
      service_ping_base.billable_users,
      seat_link_base.billable_users
    )::INT                                                                     AS billable_users,

    COALESCE(
      zuora_base.assignable_feature_set,
      dotcom_assignment_base.assignable_feature_set,
      service_ping_base.assignable_feature_set,
      seat_link_base.assignable_feature_set
    )::VARCHAR                                                                 AS assignable_feature_set

  FROM zuora_base
  FULL OUTER JOIN seat_link_base
    ON zuora_base.report_date = seat_link_base.report_date
      AND zuora_base.dim_installation_id = seat_link_base.dim_installation_id
        AND zuora_base.assignable_feature_set = seat_link_base.assignable_feature_set
          AND zuora_base.dim_subscription_id_original = seat_link_base.dim_subscription_id_original
  FULL OUTER JOIN service_ping_base
    ON COALESCE(zuora_base.report_date, seat_link_base.report_date) = service_ping_base.report_date
      AND COALESCE(zuora_base.dim_installation_id, seat_link_base.dim_installation_id) = service_ping_base.dim_installation_id
        AND COALESCE(zuora_base.assignable_feature_set, seat_link_base.assignable_feature_set) = service_ping_base.assignable_feature_set
          AND COALESCE(zuora_base.dim_subscription_id_original, seat_link_base.dim_subscription_id_original) = service_ping_base.dim_subscription_id_original
  FULL OUTER JOIN dotcom_assignment_base
    ON zuora_base.report_date = dotcom_assignment_base.report_date
      AND zuora_base.dim_namespace_id = dotcom_assignment_base.dim_namespace_id
        AND zuora_base.assignable_feature_set = dotcom_assignment_base.assignable_feature_set

)

SELECT 
  joined.report_date,
  joined.dim_installation_id,
  joined.dim_namespace_id,
  joined.dim_subscription_id,
  IFF(prep_namespace.namespace_is_internal = TRUE, TRUE, FALSE)::BOOLEAN                AS namespace_is_internal,
  joined.assignable_feature_set                                                         AS assignable_feature_set,
  UPPER(REPLACE(assignable_feature_set,' ', '_'))                                       AS assignable_feature_set_clean,
  CASE
    WHEN EXISTS (
      SELECT 1
      FROM sm_dedicated_duo_trials
      WHERE sm_dedicated_duo_trials.dim_installation_id = joined.dim_installation_id
        AND joined.report_date BETWEEN sm_dedicated_duo_trials.trial_start_date AND sm_dedicated_duo_trials.trial_end_date
        AND joined.license_users > 0 
        AND sm_dedicated_duo_trials.product_category = 'GitLab Duo Pro'
    ) OR EXISTS (
      SELECT 1
      FROM dotcom_duo_trials
      WHERE dotcom_duo_trials.dim_namespace_id = joined.dim_namespace_id
        AND joined.report_date BETWEEN dotcom_duo_trials.trial_start_date AND dotcom_duo_trials.trial_end_date
        AND joined.license_users > 0 
        AND dotcom_duo_trials.product_category = 'GitLab Duo Pro'
    )  --OR prep_subscription.is_trial_subscription = TRUE
      THEN TRUE
    ELSE FALSE
  END                                                                                 AS is_duo_pro_trial,

  CASE
    WHEN EXISTS (
      SELECT 1
      FROM sm_dedicated_duo_trials
      WHERE sm_dedicated_duo_trials.dim_installation_id = joined.dim_installation_id
        AND joined.report_date BETWEEN sm_dedicated_duo_trials.trial_start_date AND sm_dedicated_duo_trials.trial_end_date
        AND joined.license_users > 0 
        AND sm_dedicated_duo_trials.product_category = 'GitLab Duo Enterprise'
    ) OR EXISTS (
      SELECT 1
      FROM dotcom_duo_trials
      WHERE dotcom_duo_trials.dim_namespace_id = joined.dim_namespace_id
        AND joined.report_date BETWEEN dotcom_duo_trials.trial_start_date AND dotcom_duo_trials.trial_end_date
        AND joined.license_users > 0 
        AND dotcom_duo_trials.product_category = 'GitLab Duo Enterprise'
    ) --OR prep_subscription.is_trial_subscription = TRUE
      THEN TRUE
    ELSE FALSE
  END                                                                               AS is_duo_enterprise_trial,
  joined.license_users,
  joined.billable_users

FROM joined
LEFT JOIN prep_namespace
  ON joined.dim_namespace_id = prep_namespace.dim_namespace_id
LEFT JOIN prep_subscription
  ON joined.dim_subscription_id = prep_subscription.dim_subscription_id
WHERE report_date <= CURRENT_DATE
QUALIFY ROW_NUMBER() OVER (PARTITION BY joined.report_date, joined.dim_installation_id, joined.dim_namespace_id, joined.assignable_feature_set ORDER BY prep_subscription.is_trial_subscription ASC) = 1
