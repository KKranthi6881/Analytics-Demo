-- THIS MODEL WILL BE DEPRECATED SHORTLY
-- PLEASE USE PROD.restricted_safe_common_mart_customer_success.mart_ping_namespace_metric_health_score_saas INSTEAD

{{
  config(
    tags=["product", "mnpi_exception"],
    alias='mart_ping_namespace_metric_health_score_saas',
    materialized="view"
  )
}}

SELECT *
FROM {{ ref('mart_ping_namespace_metric_health_score_saas') }}
