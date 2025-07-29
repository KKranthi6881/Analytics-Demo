{{
  config(
    tags=["product", "mnpi_exception"],
    schema="common_mart_product",
    materialized="view",
    snowflake_warehouse=generate_warehouse_name('XL')
  )
}}

SELECT * 
FROM {{ ref('mart_product_usage_paid_user_metrics_monthly_report_view') }}

