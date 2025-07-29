-- THIS MODEL WILL BE DEPRECATED SHORTLY
-- PLEASE USE PROD.restricted_safe_common_mart_customer_success.mart_product_usage_paid_user_metrics_monthly INSTEAD

{{
  config(
    tags=["product", "mnpi_exception"],
    snowflake_warehouse=generate_warehouse_name('XL'),
    alias='mart_product_usage_paid_user_metrics_monthly',
    materialized="view"
  )
}}

SELECT * 
FROM {{ref('mart_product_usage_paid_user_metrics_monthly')}}