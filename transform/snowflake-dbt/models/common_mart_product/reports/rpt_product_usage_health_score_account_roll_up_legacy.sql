-- THIS MODEL WILL BE DEPRECATED SHORTLY
-- PLEASE USE PROD.restricted_safe_common_mart_customer_success.rpt_product_usage_health_score_account_roll_up INSTEAD

{{
  config(
    tags=["product", "mnpi_exception"],
    alias='rpt_product_usage_health_score_account_roll_up',
    materialized="view"
  )
}}

SELECT *
FROM {{ ref('rpt_product_usage_health_score_account_roll_up') }}
