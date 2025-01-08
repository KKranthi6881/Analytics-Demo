{{
  config(
    materialized='table',
    tags=["mnpi_exception"]
  )
}}

{{ simple_cte([
    ('prep_charge_mrr_daily', 'prep_charge_mrr_daily'),
    ('map_namespace_subscription_product', 'map_namespace_subscription_product'),
    ('map_installation_subscription_product','map_installation_subscription_product'),
    ('prep_product_detail', 'prep_product_detail'),
    ('prep_seat_link_installation_daily', 'prep_seat_link_installation_daily'),
    ('fct_ping_instance', 'fct_ping_instance')
])}},

zuora_base AS (

-- Only licence users are avaiable from zuora

  SELECT
    prep_charge_mrr_daily.date_actual                                                                                                                  AS reporting_date,

    map_namespace_subscription_product.dim_namespace_id,
    map_installation_subscription_product.dim_installation_id,

    SUM(IFF(SPLIT_PART(prep_product_detail.product_rate_plan_category, ' - ', 2) = 'GitLab Duo Pro', prep_charge_mrr_daily.quantity, NULL))            AS duo_pro_license_users_zuora,
    SUM(IFF(SPLIT_PART(prep_product_detail.product_rate_plan_category, ' - ', 2) = 'GitLab Duo Enterprise', prep_charge_mrr_daily.quantity, NULL))     AS duo_enterprise_license_users_zuora,
    SUM(IFF(SPLIT_PART(prep_product_detail.product_rate_plan_category, ' - ', 2) = 'Enterprise Agile Planning', prep_charge_mrr_daily.quantity, NULL)) AS enterprise_agile_planning_license_users_zuora

  FROM prep_charge_mrr_daily
  LEFT JOIN map_namespace_subscription_product
    ON prep_charge_mrr_daily.date_actual = map_namespace_subscription_product.date_actual
      AND prep_charge_mrr_daily.dim_subscription_id_original = map_namespace_subscription_product.dim_subscription_id_original
      AND prep_charge_mrr_daily.dim_product_detail_id = map_namespace_subscription_product.dim_product_detail_id
  LEFT JOIN map_installation_subscription_product
    ON prep_charge_mrr_daily.date_actual = map_installation_subscription_product.date_actual
      AND prep_charge_mrr_daily.dim_subscription_id_original = map_installation_subscription_product.dim_subscription_id_original
      AND prep_charge_mrr_daily.dim_product_detail_id = map_installation_subscription_product.dim_product_detail_id
  INNER JOIN prep_product_detail
    ON prep_charge_mrr_daily.dim_product_detail_id = prep_product_detail.dim_product_detail_id
  WHERE prep_charge_mrr_daily.subscription_status IN ('Active', 'Cancelled')
    AND prep_product_detail.is_licensed_user = TRUE
    AND prep_product_detail.product_category = 'Add On Services'
    AND SPLIT_PART(prep_product_detail.product_rate_plan_category, ' - ', 2) IN ('GitLab Duo Pro', 'GitLab Duo Enterprise', 'Enterprise Agile Planning')
    AND reporting_date BETWEEN '2024-02-01' AND CURRENT_DATE -- first duo pro arr
    AND (map_namespace_subscription_product.dim_namespace_id IS NOT NULL OR map_installation_subscription_product.dim_installation_id IS NOT NULL) -- Exclude records where either of the dim_namespace_id or dim_installation_id are null
  GROUP BY ALL

),

seat_link_base AS (

  SELECT
    report_date,
    dim_installation_id,
    MAX(IFF(add_on_type = 'GitLab Duo Pro', addon_purchased_seats, NULL))        AS duo_pro_license_users_seat_link,
    MAX(IFF(add_on_type = 'GitLab Duo Pro', addon_assigned_seats, NULL))         AS duo_pro_billable_users_seat_link,
    MAX(IFF(add_on_type = 'GitLab Duo Enterprise', addon_purchased_seats, NULL)) AS duo_enterprise_license_users_seat_link,
    MAX(IFF(add_on_type = 'GitLab Duo Enterprise', addon_assigned_seats, NULL))  AS duo_enterprise_billable_users_seat_link
  FROM prep_seat_link_installation_daily
  WHERE dim_installation_id IS NOT NULL
  GROUP BY report_date, dim_installation_id

),

service_ping_base AS (

  SELECT
    ping_created_at::DATE                    AS reporting_date,
    dim_installation_id,
    duo_pro_purchased_seats                  AS duo_pro_license_users_service_ping,
    duo_pro_assigned_seats                   AS duo_pro_billable_users_service_ping,
    duo_enterprise_purchased_seats           AS duo_enterprise_license_users_service_ping,
    duo_enterprise_assigned_seats            AS duo_enterprise_billable_users_service_ping
  FROM fct_ping_instance
  WHERE dim_installation_id IS NOT NULL
    AND (
      duo_pro_purchased_seats IS NOT NULL
      OR duo_pro_assigned_seats IS NOT NULL
      OR duo_enterprise_purchased_seats IS NOT NULL
      OR duo_enterprise_assigned_seats IS NOT NULL
    )
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      ping_created_at::DATE,
      dim_installation_id
    ORDER BY ping_created_at DESC
  ) = 1

)

SELECT
  COALESCE(
    zuora_base.reporting_date,
    seat_link_base.report_date,
    service_ping_base.reporting_date
  )::DATE                                                                   AS reporting_date,

  COALESCE(
    zuora_base.dim_installation_id,
    seat_link_base.dim_installation_id,
    service_ping_base.dim_installation_id
  )::VARCHAR                                                                AS dim_installation_id,

  zuora_base.dim_namespace_id::VARCHAR                                      AS dim_namespace_id,

  -- Duo Pro License Users
  COALESCE(
    zuora_base.duo_pro_license_users_zuora,
    service_ping_base.duo_pro_license_users_service_ping,
    seat_link_base.duo_pro_license_users_seat_link
  )::INT                                                                    AS duo_pro_license_users_coalesced,
  zuora_base.duo_pro_license_users_zuora::INT                               AS duo_pro_license_users_zuora,
  seat_link_base.duo_pro_license_users_seat_link::INT                       AS duo_pro_license_users_seat_link,
  service_ping_base.duo_pro_license_users_service_ping::INT                 AS duo_pro_license_users_service_ping,

  -- Duo Enterprise License Users
  COALESCE(
    zuora_base.duo_enterprise_license_users_zuora,
    service_ping_base.duo_enterprise_license_users_service_ping,
    seat_link_base.duo_enterprise_license_users_seat_link
  )::INT                                                                    AS duo_enterprise_license_users_coalesced,
  zuora_base.duo_enterprise_license_users_zuora::INT                        AS duo_enterprise_license_users_zuora,
  seat_link_base.duo_enterprise_license_users_seat_link::INT                AS duo_enterprise_license_users_seat_link,
  service_ping_base.duo_enterprise_license_users_service_ping::INT          AS duo_enterprise_license_users_service_ping,

  -- Enterprise Agile Planning License Users
  zuora_base.enterprise_agile_planning_license_users_zuora::INT             AS enterprise_agile_planning_license_users_zuora,

  -- Duo Pro Billable Users
  COALESCE(
    service_ping_base.duo_pro_billable_users_service_ping,
    seat_link_base.duo_pro_billable_users_seat_link
  )::INT                                                                    AS duo_pro_billable_users_coalesced,
  seat_link_base.duo_pro_billable_users_seat_link::INT                      AS duo_pro_billable_users_seat_link,
  service_ping_base.duo_pro_billable_users_service_ping::INT                AS duo_pro_billable_users_service_ping,

  -- Duo Enterprise Billable Users
  COALESCE(
    service_ping_base.duo_enterprise_billable_users_service_ping,
    seat_link_base.duo_enterprise_billable_users_seat_link
  )::INT                                                                    AS duo_enterprise_billable_users_coalesced,
  seat_link_base.duo_enterprise_billable_users_seat_link::INT               AS duo_enterprise_billable_users_seat_link,
  service_ping_base.duo_enterprise_billable_users_service_ping::INT         AS duo_enterprise_billable_users_service_ping

FROM zuora_base
FULL OUTER JOIN seat_link_base
  ON zuora_base.reporting_date = seat_link_base.report_date
    AND zuora_base.dim_installation_id = seat_link_base.dim_installation_id
FULL OUTER JOIN service_ping_base
  ON COALESCE(zuora_base.reporting_date, seat_link_base.report_date) = service_ping_base.reporting_date
    AND COALESCE(zuora_base.dim_installation_id, seat_link_base.dim_installation_id) = service_ping_base.dim_installation_id
