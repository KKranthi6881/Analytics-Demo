SELECT 
  mart.dim_crm_current_account_set_hierarchy_sk,
  mart.dim_order_type_id,
  mart.dim_sales_qualified_source_id,
  mart.close_date,
  SUM(mart.new_logo_count) AS new_logo_count,
  SUM(mart.net_arr) AS net_arr
FROM {{ ref('rpt_base_prospects') }} AS bp
LEFT JOIN {{ ref('mart_crm_opportunity') }} AS mart
ON bp.dim_crm_opportunity_id = mart.dim_crm_opportunity_id
WHERE bp.is_mid_market_plus = TRUE
GROUP BY 1,2,3,4