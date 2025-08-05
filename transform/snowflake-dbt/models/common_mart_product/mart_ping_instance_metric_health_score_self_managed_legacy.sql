-- THIS MODEL WILL BE DEPRECATED SHORTLY
-- PLEASE USE PROD.restricted_safe_common_mart_customer_success.mart_ping_instance_metric_health_score_self_managed INSTEAD

{{
  config(
    tags=["product", "mnpi_exception"],
    alias='mart_ping_instance_metric_health_score_self_managed',
    materialized="view"
  )
}}

SELECT *
FROM {{ ref('mart_ping_instance_metric_health_score_self_managed') }}
