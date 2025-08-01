-- THIS MODEL WILL BE DEPRECATED SHORTLY
-- PLEASE USE PROD.restricted_safe_common_mart_customer_success.mart_product_usage_paid_user_metrics_monthly INSTEAD

{{
  config(
    tags=["product", "mnpi_exception"],
    alias='mart_product_usage_paid_user_metrics_monthly',
    schema="common_mart_product",
    materialized="view"
  )
}}

SELECT *
FROM {{ ref('mart_product_usage_paid_user_metrics_monthly') }}
