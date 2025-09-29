{{ simple_cte([
    ('prep_charge_mrr_daily', 'prep_charge_mrr_daily_with_namespace_and_installation'),
    ('prep_product_detail', 'prep_product_detail'),
    ('prep_ping_instance', 'prep_ping_instance'),
    ('prep_subscription', 'prep_subscription'),
    ('prep_seat_link_installation_daily', 'prep_seat_link_installation_daily'),
    ('prep_add_on_assignment_license_billable_user', 'prep_add_on_assignment_license_billable_user'),
    ('gitlab_dotcom_gitlab_subscriptions', 'gitlab_dotcom_gitlab_subscriptions'),
    ('gitlab_dotcom_namespace_settings_snapshots_base', 'gitlab_dotcom_namespace_settings_snapshots_base'),
    ('map_namespace_subscription_product', 'map_namespace_subscription_product'),
    ('prep_date', 'prep_date')

])}},

zuora_base AS (

-- Only licence users are avaiable from zuora

  SELECT
    prep_charge_mrr_daily.date_actual::DATE                                                                                                            AS report_date,
    prep_charge_mrr_daily.dim_subscription_id,
    prep_subscription.dim_subscription_id_original,
    prep_charge_mrr_daily.dim_namespace_id::INT                                                                                                        AS dim_namespace_id,
    prep_charge_mrr_daily.dim_installation_id::VARCHAR                                                                                                 AS dim_installation_id,
    prep_product_detail.product_deployment_type,
    prep_product_detail.dim_product_tier_id,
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
        )
    AND prep_product_detail.assignable_feature_set IS NOT NULL
  GROUP BY ALL

),

seat_link_base AS (

  SELECT
    report_date,
    dim_installation_id,
    dim_subscription_id,
    dim_subscription_id_original,
    assignable_feature_set,
    dim_product_tier_id,
    product_deployment_type,
    license_user_count        AS license_users,
    active_user_count         AS billable_users
  FROM prep_seat_link_installation_daily
  WHERE assignable_feature_set IS NOT NULL
  AND assignable_feature_set != 'Duo Core' -- Exclude 'Duo Core' as we need to calculate it's user count based on the is_duo_core_features_enabled

),

most_recent_installation_ping AS (

  SELECT
    prep_ping_instance.ping_created_at,
    prep_ping_instance.dim_subscription_id,
    prep_ping_instance.dim_installation_id,
    prep_ping_instance.dim_product_tier_id,
    prep_ping_instance.is_duo_core_features_enabled,
    prep_ping_instance.duo_pro_purchased_seats,
    prep_ping_instance.duo_pro_assigned_seats,
    prep_ping_instance.duo_enterprise_purchased_seats,
    prep_ping_instance.duo_enterprise_assigned_seats,
    prep_ping_instance.duo_amazon_q_purchased_seats,
    prep_ping_instance.duo_amazon_q_assigned_seats,
    prep_ping_instance.license_user_count,
    prep_ping_instance.license_billable_users,
    prep_ping_instance.product_tier                                                                     AS ping_product_tier,
    REGEXP_REPLACE(NULLIF(prep_ping_instance.version, ''), '[^0-9.]+')                                  AS cleaned_version,
    (SPLIT_PART(cleaned_version, '.', 1)::NUMBER * 100) + (SPLIT_PART(cleaned_version, '.', 2)::NUMBER) AS major_minor_version_num,
    prep_ping_instance.ping_deployment_type                                                             AS product_deployment_type,
    prep_subscription.dim_subscription_id_original
  FROM prep_ping_instance
  LEFT JOIN prep_subscription
    ON prep_ping_instance.dim_subscription_id = prep_subscription.dim_subscription_id
  WHERE dim_installation_id IS NOT NULL -- SM & Dedicated customers only
    AND COALESCE(
      license_user_count,
      license_billable_users,
      duo_pro_purchased_seats,
      duo_pro_assigned_seats,
      duo_enterprise_purchased_seats,
      duo_enterprise_assigned_seats,
      duo_amazon_q_purchased_seats,
      duo_amazon_q_assigned_seats
    ) IS NOT NULL -- Exclude rows with null values across all provided metrics
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      ping_created_at::DATE,
      dim_installation_id
    ORDER BY ping_created_at DESC
  ) = 1

),

service_ping_unioned AS (

  SELECT
    ping_created_at::DATE                    AS report_date,
    dim_subscription_id,
    dim_subscription_id_original,
    dim_installation_id,
    dim_product_tier_id,
    product_deployment_type,
    ping_product_tier,
    major_minor_version_num,
    is_duo_core_features_enabled,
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
    dim_product_tier_id,
    product_deployment_type,
    ping_product_tier,
    major_minor_version_num,
    is_duo_core_features_enabled,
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
    dim_product_tier_id,
    product_deployment_type,
    ping_product_tier,
    major_minor_version_num,
    is_duo_core_features_enabled,
    'Duo with Amazon Q'                      AS assignable_feature_set,
    duo_amazon_q_purchased_seats             AS license_users,
    duo_amazon_q_assigned_seats              AS billable_users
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
    dim_product_tier_id,
    product_deployment_type,
    ping_product_tier,
    major_minor_version_num,
    is_duo_core_features_enabled,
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

service_ping_base AS (

  SELECT *,
      -- Duo Core is only available for paid add-ons and base tier subscriptions. Duo Core is only available for Ultimate and Premium subscriptions.
      -- In order to determine if Duo Core is enabled, we need to check if the subscription has a paid add-on or a paid base tier subscription.
        CASE
          WHEN major_minor_version_num >= 1800 -- is_duo_core_features_enabled metric included in 18.0 and above https://docs.gitlab.com/user/gitlab_duo/turn_on_off/#change-gitlab-duo-core-availability
            AND (
            assignable_feature_set LIKE '%Duo%'  -- Paid Duo add-ons
            OR (
                assignable_feature_set = 'GitLab' -- Paid base tier subscriptions
                AND ping_product_tier IN ('Ultimate','Premium') -- Duo Core is only available for paid base Ultimate & Premium tier subscriptions
            )
            )
          THEN 
            CASE
              WHEN is_duo_core_features_enabled = TRUE
                THEN 'Duo Core Features Enabled'
              WHEN is_duo_core_features_enabled = FALSE
                THEN 'Duo Core Features Disabled'
              -- is_duo_core_features_enabled metric was classified as optional until v18.0. 
              -- When instances choose not to send this optional metric (by not selecting the 'Include optional data in Service Ping' checkbox in the admin settings) the value will be 'Did Not Report'
              -- In the case where this metric is not available, but Service Ping was sent with the is_duo_core_features_enabled value not selected, this will be 'No Action Taken'
              WHEN is_duo_core_features_enabled IS NULL AND major_minor_version_num = 1800
                THEN 'Did Not Report'
              -- starting 18.1 it was changed from optional to operational metric, so NULLs implies that customer has not performed any action 
              WHEN is_duo_core_features_enabled IS NULL AND major_minor_version_num > 1800
                THEN 'No Action Taken'
            END
          ELSE NULL -- when not eligible, status should be null
        END AS duo_core_status
  FROM service_ping_unioned

),

map_subscription_namespace_product_gitlab AS (

  SELECT DISTINCT
    map_namespace_subscription_product.date_actual,
    map_namespace_subscription_product.dim_namespace_id,
    map_namespace_subscription_product.dim_subscription_id,
    map_namespace_subscription_product.dim_subscription_id_original,
    prep_product_detail.product_category,
    prep_product_detail.assignable_feature_set,
    prep_product_detail.dim_product_tier_id,
    prep_product_detail.product_deployment_type,
    prep_product_detail.product_tier_name
  FROM map_namespace_subscription_product
  LEFT JOIN prep_product_detail
    ON map_namespace_subscription_product.dim_product_detail_id = prep_product_detail.dim_product_detail_id
    AND prep_product_detail.assignable_feature_set IS NOT NULL
  WHERE prep_product_detail.product_category IS NOT NULL

),

saas_subscriptions AS (

  SELECT
    prep_date.date_actual                                                   AS report_date,
    map_subscription_namespace_product_gitlab.dim_subscription_id,
    map_subscription_namespace_product_gitlab.dim_subscription_id_original,
    gitlab_dotcom_gitlab_subscriptions.namespace_id                         AS dim_namespace_id,
    map_subscription_namespace_product_gitlab.dim_product_tier_id,
    map_subscription_namespace_product_gitlab.product_deployment_type,
    map_subscription_namespace_product_gitlab.assignable_feature_set,
    gitlab_dotcom_gitlab_subscriptions.seats                                AS license_users,
    gitlab_dotcom_gitlab_subscriptions.seats_in_use                         AS billable_users
  FROM prod.legacy.gitlab_dotcom_gitlab_subscriptions
  INNER JOIN prod.common_prep.prep_date
    ON prep_date.date_actual >= DATE(gitlab_dotcom_gitlab_subscriptions.valid_from)
    AND (prep_date.date_actual < DATE(gitlab_dotcom_gitlab_subscriptions.valid_to) 
      OR gitlab_dotcom_gitlab_subscriptions.valid_to IS NULL)
    AND prep_date.date_actual < CURRENT_DATE()
  LEFT JOIN map_subscription_namespace_product_gitlab
    ON prep_date.date_actual = map_subscription_namespace_product_gitlab.date_actual
      AND gitlab_dotcom_gitlab_subscriptions.namespace_id = map_subscription_namespace_product_gitlab.dim_namespace_id
  WHERE map_subscription_namespace_product_gitlab.dim_subscription_id IS NOT NULL
    AND map_subscription_namespace_product_gitlab.assignable_feature_set IS NOT NULL
    AND map_subscription_namespace_product_gitlab.product_category = 'Base Products'

),

namespaces_with_duo_core_enabled AS (

  SELECT DISTINCT
    prep_date.date_day,
    namespace_settings.dim_namespace_id,
    namespace_settings.is_duo_core_features_enabled,
    CASE 
      WHEN namespace_settings.is_duo_core_features_enabled = TRUE
        THEN 'Duo Core Features Enabled'
      WHEN namespace_settings.is_duo_core_features_enabled = FALSE
        THEN 'Duo Core Features Disabled'
      WHEN namespace_settings.is_duo_core_features_enabled IS NULL
        THEN 'No Action Taken'
    END                                                                       AS duo_core_status,
    -- ideally this should be a subset of the add-on and the base-tier records for the namespaces, 
    -- if there are only few records coming for this assignable_feature_set then just remove it and filter non null assignable_feature_set 
    'Duo Core'                                                                AS assignable_feature_set
  FROM gitlab_dotcom_namespace_settings_snapshots_base AS namespace_settings
  INNER JOIN prep_date
    ON prep_date.date_day >= namespace_settings.valid_from
    AND (prep_date.date_day < namespace_settings.valid_to OR namespace_settings.valid_to IS NULL)
    AND prep_date.date_day <= CURRENT_DATE  -- Limit to current date
  INNER JOIN map_subscription_namespace_product_gitlab -- Limit to paid subscriptions
    ON prep_date.date_day = map_subscription_namespace_product_gitlab.date_actual
    AND namespace_settings.dim_namespace_id = map_subscription_namespace_product_gitlab.dim_namespace_id
  WHERE prep_date.date_day >= '2025-05-15' -- Duo Core Launch date
    AND map_subscription_namespace_product_gitlab.dim_subscription_id IS NOT NULL
    AND map_subscription_namespace_product_gitlab.assignable_feature_set IS NOT NULL
    -- Duo Core is only available for subscriptions with paid duo add-ons along with paid ultimate and premium base tier subscriptions
    AND (
            map_subscription_namespace_product_gitlab.assignable_feature_set LIKE '%Duo%'  -- Paid Duo add-ons
        OR (
            map_subscription_namespace_product_gitlab.assignable_feature_set = 'GitLab' -- Paid base tier subscriptions
            AND map_subscription_namespace_product_gitlab.product_tier_name IN ('SaaS - Ultimate','SaaS - Premium')
        )
    )

),

joined AS (

  SELECT DISTINCT
    COALESCE(
      zuora_base.report_date,
      prep_add_on_assignment_license_billable_user.report_date,
      seat_link_base.report_date,
      service_ping_base.report_date,
      saas_subscriptions.report_date
    )::DATE                                                                    AS report_date,

    COALESCE(
      zuora_base.dim_installation_id,
      seat_link_base.dim_installation_id,
      service_ping_base.dim_installation_id
    )::VARCHAR                                                                 AS dim_installation_id,

    COALESCE(
      zuora_base.dim_namespace_id,
      prep_add_on_assignment_license_billable_user.dim_namespace_id,
      saas_subscriptions.dim_namespace_id
    )::INT                                                                     AS dim_namespace_id,

    COALESCE(
      zuora_base.dim_subscription_id,
      seat_link_base.dim_subscription_id,
      service_ping_base.dim_subscription_id,
      prep_add_on_assignment_license_billable_user.dim_subscription_id,
      saas_subscriptions.dim_subscription_id
    )::VARCHAR                                                                 AS dim_subscription_id,

    COALESCE(
      zuora_base.dim_product_tier_id,
      seat_link_base.dim_product_tier_id,
      service_ping_base.dim_product_tier_id,
      saas_subscriptions.dim_product_tier_id
    )::VARCHAR                                                                 AS dim_product_tier_id,

    COALESCE(
      service_ping_base.is_duo_core_features_enabled,
      namespaces_with_duo_core_enabled.is_duo_core_features_enabled,
      NULL  -- Default to NULL when not found in either source
    )::BOOLEAN                                                                 AS is_duo_core_features_enabled,

    -- wherever duo_core_status is filled then those namespaces/installations were eligible for Duo Core, not every NULL is_duo_core_features_enabled record mean Duo Core was eligible
    COALESCE(
      service_ping_base.duo_core_status,
      namespaces_with_duo_core_enabled.duo_core_status,
      NULL  -- Default to NULL when not found in either source
    )::VARCHAR                                                                 AS duo_core_status,

    -- License Users
    COALESCE(
      zuora_base.license_users,
      prep_add_on_assignment_license_billable_user.license_users,
      service_ping_base.license_users,
      seat_link_base.license_users,
      saas_subscriptions.license_users
    )::INT                                                                     AS license_users,

    -- Billable Users
    COALESCE(
      prep_add_on_assignment_license_billable_user.billable_users,
      service_ping_base.billable_users,
      seat_link_base.billable_users,
      saas_subscriptions.billable_users
    )::INT                                                                     AS billable_users,

    -- License Users Source
    CASE
      WHEN zuora_base.license_users IS NOT NULL 
        THEN 'zuora'
      WHEN prep_add_on_assignment_license_billable_user.license_users IS NOT NULL 
        THEN 'dotcom_assignment'
      WHEN service_ping_base.license_users IS NOT NULL 
        THEN 'service_ping'
      WHEN seat_link_base.license_users IS NOT NULL 
        THEN 'seat_link'
      WHEN saas_subscriptions.license_users IS NOT NULL
        THEN 'gitlab_dotcom_gitlab_subscriptions'
      ELSE 'unknown'
    END                                                                        AS license_users_source,

    -- Billable Users Source
    CASE
      WHEN prep_add_on_assignment_license_billable_user.billable_users IS NOT NULL 
        THEN 'dotcom_assignment'
      WHEN service_ping_base.billable_users IS NOT NULL 
        THEN 'service_ping'
      WHEN seat_link_base.billable_users IS NOT NULL 
        THEN 'seat_link'
      WHEN saas_subscriptions.billable_users IS NOT NULL
        THEN 'gitlab_dotcom_gitlab_subscriptions'
      ELSE 'unknown'
    END                                                                        AS billable_users_source,

    COALESCE(
      zuora_base.assignable_feature_set,
      prep_add_on_assignment_license_billable_user.assignable_feature_set,
      service_ping_base.assignable_feature_set,
      seat_link_base.assignable_feature_set,
      saas_subscriptions.assignable_feature_set,
      service_ping_base.assignable_feature_set,
      namespaces_with_duo_core_enabled.assignable_feature_set
    )::VARCHAR                                                                 AS assignable_feature_set,

    COALESCE(
      zuora_base.product_deployment_type,
      prep_add_on_assignment_license_billable_user.product_deployment_type,
      service_ping_base.product_deployment_type,
      seat_link_base.product_deployment_type,
      saas_subscriptions.product_deployment_type
    )::VARCHAR                                                                 AS product_deployment_type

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
  FULL OUTER JOIN prep_add_on_assignment_license_billable_user
    ON zuora_base.report_date = prep_add_on_assignment_license_billable_user.report_date
      AND zuora_base.dim_namespace_id = prep_add_on_assignment_license_billable_user.dim_namespace_id
        AND zuora_base.assignable_feature_set = prep_add_on_assignment_license_billable_user.assignable_feature_set
  FULL OUTER JOIN saas_subscriptions
    ON zuora_base.report_date = saas_subscriptions.report_date
      AND zuora_base.dim_namespace_id = saas_subscriptions.dim_namespace_id
      AND zuora_base.dim_subscription_id = saas_subscriptions.dim_subscription_id
      AND zuora_base.assignable_feature_set = saas_subscriptions.assignable_feature_set
-- Duo Core is enabled for a subset of base tier subscriptions therefore we don't need to do an OUTER JOIN
  LEFT JOIN namespaces_with_duo_core_enabled
    ON COALESCE(zuora_base.report_date, prep_add_on_assignment_license_billable_user.report_date, saas_subscriptions.report_date) = namespaces_with_duo_core_enabled.date_day 
      AND COALESCE(zuora_base.dim_namespace_id, prep_add_on_assignment_license_billable_user.dim_namespace_id, saas_subscriptions.dim_namespace_id) = namespaces_with_duo_core_enabled.dim_namespace_id

)

SELECT
  joined.report_date,
  joined.dim_installation_id,
  joined.dim_namespace_id,
  joined.dim_subscription_id,
  prep_subscription.dim_subscription_id_original,
  prep_subscription.dim_crm_account_id,
  joined.is_duo_core_features_enabled,
  joined.duo_core_status,
  joined.assignable_feature_set                          AS assignable_feature_set,
  joined.dim_product_tier_id,
  joined.product_deployment_type,
  joined.license_users_source,
  joined.billable_users_source,
  joined.license_users,
  joined.billable_users,
  DIV0(joined.billable_users, joined.license_users)      AS utilization_rate
FROM joined
LEFT JOIN prep_subscription
  ON joined.dim_subscription_id = prep_subscription.dim_subscription_id
WHERE report_date <= CURRENT_DATE
QUALIFY ROW_NUMBER() OVER (PARTITION BY joined.report_date, joined.dim_installation_id, joined.dim_namespace_id, joined.assignable_feature_set ORDER BY prep_subscription.is_trial_subscription ASC) = 1
