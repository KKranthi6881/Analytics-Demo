{{
  config(
    materialized='table',
    tags=["mnpi_exception"]
  )
}}

{{ simple_cte([
    ('prep_charge_mrr_daily', 'prep_charge_mrr_daily'),
    ('prep_product_detail', 'prep_product_detail'),
    ('mart_arr', 'mart_arr')
])}}

SELECT
  prep_charge_mrr_daily.date_actual                                    AS reporting_date,

  prep_charge_mrr_daily.dim_subscription_id,
  prep_charge_mrr_daily.dim_crm_account_id,
 
  prep_product_detail.product_deployment_type,
  SPLIT_PART(prep_product_detail.product_rate_plan_category, ' - ', 2) AS add_on_name,

  SUM(prep_charge_mrr_daily.quantity)                                  AS license_user_count_zuora
FROM prep_charge_mrr_daily
INNER JOIN prep_product_detail
  ON prep_charge_mrr_daily.dim_product_detail_id = prep_product_detail.dim_product_detail_id
WHERE prep_charge_mrr_daily.subscription_status IN ('Active', 'Cancelled')
  AND prep_product_detail.is_licensed_user = TRUE
  AND prep_product_detail.product_category = 'Add On Services'
  AND add_on_name IN ('GitLab Duo Pro', 'GitLab Duo Enterprise', 'Enterprise Agile Planning')
  AND reporting_date BETWEEN '2024-02-01' AND CURRENT_DATE -- first duo pro arr
GROUP BY ALL
ORDER BY 1 DESC, 2
