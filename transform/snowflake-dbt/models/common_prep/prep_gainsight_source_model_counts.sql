WITH filtered_seats AS (

  SELECT *
  FROM {{ ref('customers_db_license_seat_links_source') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY zuora_subscription_id, report_date ORDER BY updated_at DESC) = 1

),

counts AS (

  SELECT
    'version_raw_usage_data_source' AS model_name,
    COUNT(*)                        AS row_count
  FROM {{ ref('version_raw_usage_data_source') }}

  UNION ALL

  SELECT
    'version_usage_data_source' AS model_name,
    COUNT(*)                    AS row_count
  FROM {{ ref('version_usage_data_source') }}

  UNION ALL

  SELECT
    'zuora_subscription_source' AS model_name,
    COUNT(*)                    AS row_count
  FROM {{ ref('zuora_subscription_source') }}

  UNION ALL

  SELECT
    'zuora_rate_plan_source' AS model_name,
    COUNT(*)                 AS row_count
  FROM {{ ref('zuora_rate_plan_source') }}

  UNION ALL

  SELECT
    'customers_db_orders_source' AS model_name,
    COUNT(*)                     AS row_count
  FROM {{ ref('prep_order_union') }}

  UNION ALL

  SELECT
    'customers_db_license_seat_links_source' AS model_name,
    COUNT(*)                                 AS row_count
  FROM filtered_seats

)

SELECT * 
FROM counts
