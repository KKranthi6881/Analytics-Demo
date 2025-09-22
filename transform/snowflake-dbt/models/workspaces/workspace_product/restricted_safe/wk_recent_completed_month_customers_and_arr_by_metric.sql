{{ config({
  "materialized": "table",
  "tags": ["product", "mnpi_exception"]
  })
}}

WITH mart_arr AS ( -- All SM customers -- multiple product tiers and delivery types can exist per customer per month

    SELECT 
        arr_month,
        crm_account_name,
        dim_crm_account_id,
        SPLIT_PART(product_tier_name,' - ',2)   AS product_tier_clean,
        product_deployment_type,
        parent_crm_account_region,
        parent_crm_account_sales_segment,
        parent_crm_account_industry,
        SUM(mrr)                                AS mrr,
        SUM(arr)                                AS arr,
        SUM(quantity)                           AS seat_count
    FROM {{ ref('mart_arr') }}
    WHERE arr_month = DATE_TRUNC('month', DATEADD(month, -1, current_date)) --latest full month
    AND product_category = 'Base Products'
        AND is_licensed_user_base_product = TRUE
    GROUP BY ALL
    ORDER BY 1 ASC

), metric_name_customers AS (

    SELECT
        ping_created_date_month,
        product_entity_id,
        crm_account_name, 
        dim_crm_account_id,
        ping_product_tier,
        ping_deployment_type,
        section_name,
        metrics_path,
        MAX(monthly_metric_value)               AS monthly_metric_value,
        MAX(metric_value)                       AS total_metric_value
    FROM {{ ref('wk_mart_ping_product_entity_metric_monthly_all_deployments') }}
    WHERE monthly_metric_value > 0
        AND ping_created_date_month = DATE_TRUNC('month', DATEADD(month, -1, current_date)) --latest full month;
    GROUP BY ALL

), base AS (

    SELECT 
      mart_arr.arr_month                           AS reporting_month,
      mart_arr.crm_account_name,
      metric_name_customers.product_entity_id,
      mart_arr.product_tier_clean                  AS product_tier,
      mart_arr.parent_crm_account_region,
      mart_arr.parent_crm_account_sales_segment,
      mart_arr.parent_crm_account_industry,
      mart_arr.mrr,
      mart_arr.arr,
      mart_arr.seat_count,
      metric_name_customers.ping_deployment_type,
      metric_name_customers.metrics_path,
      CASE WHEN seat_count BETWEEN 1 AND 5 THEN '1 - 5'
           WHEN seat_count BETWEEN 6 AND 10 THEN '6 - 10'
           WHEN seat_count BETWEEN 11 AND 15 THEN '11 - 15'
           WHEN seat_count BETWEEN 16 AND 25 THEN '16 - 25'
           WHEN seat_count BETWEEN 26 AND 35 THEN '26 - 35'
           WHEN seat_count BETWEEN 36 AND 55 THEN '36 - 55'
           WHEN seat_count BETWEEN 56 AND 85 THEN '56 - 85'
           WHEN seat_count BETWEEN 86 AND 150 THEN '86 - 150'
           WHEN seat_count BETWEEN 151 AND 350 THEN '151 - 350'
           WHEN seat_count > 350 THEN '> 350'
           ELSE 'error'        END          AS seat_count_bins,  -- informed by percentile calculations ran on 2024-04-15
      metric_name_customers.section_name,
      metric_name_customers.monthly_metric_value,
      metric_name_customers.total_metric_value
    FROM mart_arr
    INNER JOIN metric_name_customers
      ON metric_name_customers.dim_crm_account_id = mart_arr.dim_crm_account_id
      AND metric_name_customers.ping_created_date_month = mart_arr.arr_month
      AND LOWER(metric_name_customers.ping_product_tier) = LOWER(mart_arr.product_tier_clean)
      AND metric_name_customers.ping_deployment_type = mart_arr.product_deployment_type

)

SELECT 
* 
FROM base
