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
    ('fct_ping_instance', 'fct_ping_instance'),
    ('gitlab_dotcom_subscription_add_on_purchases', 'gitlab_dotcom_subscription_add_on_purchases'),
    ('gitlab_dotcom_subscription_add_on_purchases_snapshots_base', 'gitlab_dotcom_subscription_add_on_purchases_snapshots_base'),
    ('gitlab_dotcom_subscription_user_add_on_assignments', 'gitlab_dotcom_subscription_user_add_on_assignments_source'),
    ('gitlab_dotcom_memberships', 'gitlab_dotcom_memberships'),
    ('mart_charge', 'mart_charge')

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
      AND prep_charge_mrr_daily.dim_subscription_id = map_namespace_subscription_product.dim_subscription_id
      AND prep_charge_mrr_daily.dim_product_detail_id = map_namespace_subscription_product.dim_product_detail_id
  LEFT JOIN map_installation_subscription_product
    ON prep_charge_mrr_daily.date_actual = map_installation_subscription_product.date_actual
      AND prep_charge_mrr_daily.dim_subscription_id = map_installation_subscription_product.dim_subscription_id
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

),

dotcom_add_on_purchases AS (

  SELECT 
    purchases_snapshot.id,
    purchases_snapshot.namespace_id,
    purchases_snapshot.subscription_add_on_id,
    purchases_snapshot.quantity,
    purchases_snapshot.corrected_purchase_date,
    purchases_snapshot.expires_on
  FROM gitlab_dotcom_subscription_add_on_purchases_snapshots_base AS purchases_snapshot
  -- To get only valid rows. gitlab_dotcom_susbcription_add_on_purchases has some invalid charges. More details here https://gitlab.com/gitlab-data/product-analytics/-/merge_requests/153#note_2033854134
  INNER JOIN mart_charge -- Can't join in the gitlab_dotcom_subscription_add_on_purchases_snapshots_base table because the grain of the model changes without aggregating or using a QUALIFY statement.
    ON purchases_snapshot.purchase_xid = mart_charge.subscription_name
    AND purchases_snapshot.namespace_id = mart_charge.ultimate_parent_namespace_id
    AND mart_charge.product_rate_plan_name LIKE '%Duo%'
  WHERE purchase_xid NOT LIKE '%trial%'
    AND purchase_xid NOT LIKE '%gitlab%'
    AND purchase_xid NOT LIKE '%team%'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY
      namespace_id,
      subscription_add_on_id
    ORDER BY valid_from DESC
  ) = 1

),

dotcom_add_on_assignments AS ( -- CTE to get number of seats assigned per namepsace ID

  SELECT
    memebership.namespace_id,
    assignments.created_at,
    COUNT(DISTINCT assignments.user_id) AS number_of_seats_assigned
  FROM gitlab_dotcom_subscription_user_add_on_assignments AS assignments
  INNER JOIN gitlab_dotcom_subscription_add_on_purchases AS purchases
    ON assignments.add_on_purchase_id = purchases.id
  INNER JOIN gitlab_dotcom_memberships AS memebership
    ON memebership.user_id = assignments.user_id
    AND memebership.namespace_id = purchases.namespace_id
  -- Exclude deleted rows -- https://gitlab.com/gitlab-data/analytics/-/issues/17911#note_1855404601
  WHERE (assignments.pgp_is_deleted = FALSE OR assignments.pgp_is_deleted IS NULL)
        AND purchase_xid NOT LIKE '%trial%'
        AND purchase_xid NOT LIKE '%gitlab%'
        AND purchase_xid NOT LIKE '%team%'
  GROUP BY ALL

),

dotcom_assignment_base AS (

  SELECT
    -- Compared to the FulfillmentProvisionGitLab_comDuoProSeatAdoption Dashboard this logic contains upgrades/downgrades from Duo Pro and has all the inactive susbcriptions (records which have an expires_on > CURRENT_DATE())
    purchases_snapshot.namespace_id                                                                           AS dim_namespace_id,
    purchases_snapshot.corrected_purchase_date                                                                AS purchase_date,
    MAX(IFF(purchases_snapshot.subscription_add_on_id = 1000002, purchases_snapshot.quantity, NULL))          AS duo_pro_license_users_assignment_table,
    MAX(IFF(purchases_snapshot.subscription_add_on_id = 1000035, purchases_snapshot.quantity, NULL))          AS duo_enterprise_license_users_assignment_table,
    SUM(IFF(purchases_snapshot.subscription_add_on_id = 1000002, assignments.number_of_seats_assigned, NULL)) AS duo_pro_billable_users_assignment_table,
    SUM(IFF(purchases_snapshot.subscription_add_on_id = 1000035, assignments.number_of_seats_assigned, NULL)) AS duo_enterprise_billable_users_assignment_table
  FROM dotcom_add_on_purchases AS purchases_snapshot
  LEFT JOIN dotcom_add_on_assignments AS assignments -- All this to do a LEFT JOIN but this doesn't gives correct results!
    ON purchases_snapshot.namespace_id = assignments.namespace_id
    -- Assignment happens for the right product type, ideally subscription_add_on_id should be present in assignments table, it can be joined with purchases but purchases is not type 2 table yet.
    AND DATE(assignments.created_at) >=  DATE(purchases_snapshot.corrected_purchase_date)    
  GROUP BY ALL

)

SELECT
  COALESCE(
    zuora_base.reporting_date,
    dotcom_assignment_base.purchase_date,
    seat_link_base.report_date,
    service_ping_base.reporting_date
  )::DATE                                                                    AS reporting_date,

  COALESCE(
    zuora_base.dim_installation_id,
    seat_link_base.dim_installation_id,
    service_ping_base.dim_installation_id
  )::VARCHAR                                                                 AS dim_installation_id,

  COALESCE(
    zuora_base.dim_namespace_id,
    dotcom_assignment_base.dim_namespace_id
  )::VARCHAR                                                                 AS dim_namespace_id,

  -- Duo Pro License Users
  COALESCE(
    zuora_base.duo_pro_license_users_zuora,
    dotcom_assignment_base.duo_pro_license_users_assignment_table,
    service_ping_base.duo_pro_license_users_service_ping,
    seat_link_base.duo_pro_license_users_seat_link
  )::INT                                                                     AS duo_pro_license_users_coalesced,

  zuora_base.duo_pro_license_users_zuora::INT                                AS duo_pro_license_users_zuora,
  dotcom_assignment_base.duo_pro_license_users_assignment_table::INT         AS duo_pro_license_users_assignment_table,
  seat_link_base.duo_pro_license_users_seat_link::INT                        AS duo_pro_license_users_seat_link,
  service_ping_base.duo_pro_license_users_service_ping::INT                  AS duo_pro_license_users_service_ping,

  -- Duo Enterprise License Users
  COALESCE(
    zuora_base.duo_enterprise_license_users_zuora,
    dotcom_assignment_base.duo_enterprise_license_users_assignment_table,
    service_ping_base.duo_enterprise_license_users_service_ping,
    seat_link_base.duo_enterprise_license_users_seat_link
  )::INT                                                                     AS duo_enterprise_license_users_coalesced,

  dotcom_assignment_base.duo_enterprise_license_users_assignment_table       AS duo_enterprise_license_users_assignment_table,
  zuora_base.duo_enterprise_license_users_zuora::INT                         AS duo_enterprise_license_users_zuora,
  seat_link_base.duo_enterprise_license_users_seat_link::INT                 AS duo_enterprise_license_users_seat_link,
  service_ping_base.duo_enterprise_license_users_service_ping::INT           AS duo_enterprise_license_users_service_ping,

  -- Enterprise Agile Planning License Users
  zuora_base.enterprise_agile_planning_license_users_zuora::INT              AS enterprise_agile_planning_license_users_zuora,

  -- Duo Pro Billable Users
  COALESCE(
    dotcom_assignment_base.duo_pro_billable_users_assignment_table,
    service_ping_base.duo_pro_billable_users_service_ping,
    seat_link_base.duo_pro_billable_users_seat_link
  )::INT                                                                     AS duo_pro_billable_users_coalesced,

  dotcom_assignment_base.duo_pro_billable_users_assignment_table::INT        AS duo_pro_billable_users_assignment_table,
  seat_link_base.duo_pro_billable_users_seat_link::INT                       AS duo_pro_billable_users_seat_link,
  service_ping_base.duo_pro_billable_users_service_ping::INT                 AS duo_pro_billable_users_service_ping,

  -- Duo Enterprise Billable Users

  COALESCE(
    dotcom_assignment_base.duo_enterprise_billable_users_assignment_table,
    service_ping_base.duo_enterprise_billable_users_service_ping,
    seat_link_base.duo_enterprise_billable_users_seat_link
  )::INT                                                                     AS duo_enterprise_billable_users_coalesced,

  dotcom_assignment_base.duo_enterprise_billable_users_assignment_table::INT AS duo_enterprise_billable_users_assignment_table,
  seat_link_base.duo_enterprise_billable_users_seat_link::INT                AS duo_enterprise_billable_users_seat_link,
  service_ping_base.duo_enterprise_billable_users_service_ping::INT          AS duo_enterprise_billable_users_service_ping

FROM zuora_base
FULL OUTER JOIN seat_link_base
  ON zuora_base.reporting_date = seat_link_base.report_date
    AND zuora_base.dim_installation_id = seat_link_base.dim_installation_id
FULL OUTER JOIN service_ping_base
  ON COALESCE(zuora_base.reporting_date, seat_link_base.report_date) = service_ping_base.reporting_date
    AND COALESCE(zuora_base.dim_installation_id, seat_link_base.dim_installation_id) = service_ping_base.dim_installation_id
FULL OUTER JOIN dotcom_assignment_base
  ON zuora_base.reporting_date::DATE = dotcom_assignment_base.purchase_date::DATE
    AND zuora_base.dim_namespace_id::VARCHAR = dotcom_assignment_base.dim_namespace_id::VARCHAR
