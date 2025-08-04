{{
  config(
    tags=["product", "mnpi_exception"],
    alias="mart_product_usage_paid_user_metrics_monthly_report_view",
    schema="common_mart_product",
    materialized="view"
    )
}}

SELECT *
FROM {{ ref('mart_product_usage_paid_user_metrics_monthly_report_view') }}
