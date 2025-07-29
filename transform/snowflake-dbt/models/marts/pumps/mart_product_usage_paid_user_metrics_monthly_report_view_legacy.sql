{{
  config(
    tags=["product", "mnpi_exception"],
    alias="mart_product_usage_paid_user_metrics_monthly_report_view",
    materialized="view",
    snowflake_warehouse=generate_warehouse_name('XL')
  )
}}

SELECT * 
FROM {{ ref('mart_product_usage_paid_user_metrics_monthly_report_view') }}

