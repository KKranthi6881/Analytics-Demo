SELECT 
  mart.dim_crm_current_account_set_hierarchy_sk,
  order.dim_order_type_id, -- there is no mart order type id
  mart.dim_sales_qualified_source_id,
  mart.close_date,
  SUM(mart.new_logo_count) AS new_logo_count,
  SUM(mart.net_arr) AS net_arr
FROM {{ ref('rpt_base_prospects') }} AS bp
LEFT JOIN {{ ref('mart_crm_opportunity') }} AS mart
ON bp.dim_crm_opportunity_id = mart.dim_crm_opportunity_id
LEFT JOIN {{ ref('dim_order_type') }} AS order
ON mart.order_type = dim_order_type.order_type_name
WHERE bp.is_mid_market_plus = TRUE
GROUP BY 1,2,3,4