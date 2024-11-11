{{
  config(
    materialized='table',
    tags=["mnpi_exception"]
  )
}}

{{ simple_cte([
    ('prep_charge_mrr_daily', 'prep_charge_mrr_daily'),
    ('map_namespace_subscription_product', 'map_namespace_subscription_product'),
    ('map_installation_subscription_product','map_installation_subscription_product'),
    ('prep_product_detail', 'prep_product_detail')
])}}

SELECT
  prep_charge_mrr_daily.date_actual                                    AS reporting_date,

  prep_charge_mrr_daily.dim_subscription_id,
  prep_charge_mrr_daily.dim_product_detail_id,
  prep_charge_mrr_daily.dim_crm_account_id,
  map_namespace_subscription_product.dim_namespace_id,
  map_installation_subscription_product.dim_installation_id,

  prep_product_detail.product_deployment_type,
  SPLIT_PART(prep_product_detail.product_rate_plan_category, ' - ', 2) AS add_on_name,

  SUM(prep_charge_mrr_daily.quantity)                                  AS license_user_count_zuora
FROM prep_charge_mrr_daily
LEFT JOIN map_namespace_subscription_product
  ON prep_charge_mrr_daily.date_actual = map_namespace_subscription_product.date_actual
    AND prep_charge_mrr_daily.dim_subscription_id = map_namespace_subscription_product.dim_subscription_id
    AND prep_charge_mrr_daily.dim_product_detail_id = map_namespace_subscription_product.dim_product_detail_id
LEFT JOIN map_installation_subscription_product
  ON prep_charge_mrr_daily.date_actual = map_installation_subscription_product.date_actual
    AND prep_charge_mrr_daily.dim_subscription_id = map_installation_subscription_product.dim_subscription_id
    AND prep_charge_mrr_daily.dim_product_detail_id = map_installation_subscription_product.dim_product_detail_id
INNER JOIN prep_product_detail
  ON prep_charge_mrr_daily.dim_product_detail_id = prep_product_detail.dim_product_detail_id
WHERE prep_charge_mrr_daily.subscription_status IN ('Active', 'Cancelled')
  AND prep_product_detail.is_licensed_user = TRUE
  AND prep_product_detail.product_category = 'Add On Services'
  AND add_on_name IN ('GitLab Duo Pro', 'GitLab Duo Enterprise', 'Enterprise Agile Planning')
  AND reporting_date BETWEEN '2024-02-01' AND CURRENT_DATE -- first duo pro arr
GROUP BY ALL
