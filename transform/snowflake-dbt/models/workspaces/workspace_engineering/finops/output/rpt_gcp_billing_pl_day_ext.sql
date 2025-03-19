{{ config(
    materialized='table',
          )
}}

SELECT 
  date_day,
  gcp_project_id,
  gcp_service_description,
  gcp_sku_description,
  infra_label,
  env_label,
  runner_label,
  full_path,
  pl_category,
  usage_unit,
  pricing_unit,
  usage_amount,
  usage_amount_in_pricing_units,
  cost_before_credits,
  net_cost,
  from_mapping,
  combined_pk,
  pl_pk
FROM {{ ref('rpt_gcp_billing_line_item_with_lookback') }}

