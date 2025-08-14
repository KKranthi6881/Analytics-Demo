-- THIS MODEL WILL BE DEPRECATED SHORTLY
-- PLEASE USE PROD.restricted_safe_common_mart_customer_success.rpt_gainsight_metrics_monthly_paid_self_managed INSTEAD

{{
  config(
    tags=["product", "mnpi_exception"],
    alias='rpt_gainsight_metrics_monthly_paid_self_managed',
    materialized="view"
  )
}}

SELECT *
FROM {{ ref('rpt_gainsight_metrics_monthly_paid_self_managed') }}
