{{ simple_cte([
    ('rpt_arr_snapshot_combined_8th_calendar_day','rpt_arr_snapshot_combined_8th_calendar_day'),
    ('rpt_arr_snapshot_combined_5th_calendar_day','rpt_arr_snapshot_combined_5th_calendar_day')
]) }},

unioned AS (

    SELECT
      arr_month,
      is_arr_month_finalized,
      fiscal_quarter_name_fy,
      fiscal_year,
      subscription_start_month,
      subscription_end_month,
      dim_billing_account_id,
      sold_to_country,
      billing_account_name,
      billing_account_number,
      dim_crm_account_id,
      dim_parent_crm_account_id,
      parent_crm_account_name,
      parent_crm_account_billing_country,
      parent_crm_account_sales_segment,
      parent_crm_account_industry,
      parent_crm_account_geo,
      parent_crm_account_owner_team,
      parent_crm_account_sales_territory,
      dim_subscription_id,
      subscription_name,
      subscription_status,
      subscription_sales_type,
      product_name,
      product_name_grouped,
      product_rate_plan_name,
      product_rate_plan_charge_name,
      product_deployment_type,
      product_tier_name,
      product_delivery_type,
      product_ranking,
      service_type,
      unit_of_measure,
      mrr,
      arr,
      quantity,
      is_arpu,
      is_licensed_user,
      parent_account_cohort_month,
      months_since_parent_account_cohort_start,
      arr_band_calc,
      parent_crm_account_employee_count_band
    FROM rpt_arr_snapshot_combined_8th_calendar_day
    WHERE arr_month < '2024-03-01'

    UNION ALL

    SELECT
      arr_month,
      is_arr_month_finalized,
      fiscal_quarter_name_fy,
      fiscal_year,
      subscription_start_month,
      subscription_end_month,
      dim_billing_account_id,
      sold_to_country,
      billing_account_name,
      billing_account_number,
      dim_crm_account_id,
      dim_parent_crm_account_id,
      parent_crm_account_name,
      parent_crm_account_billing_country,
      parent_crm_account_sales_segment,
      parent_crm_account_industry,
      parent_crm_account_geo,
      parent_crm_account_owner_team,
      parent_crm_account_sales_territory,
      dim_subscription_id,
      subscription_name,
      subscription_status,
      subscription_sales_type,
      product_name,
      product_name_grouped,
      product_rate_plan_name,
      product_rate_plan_charge_name,
      product_deployment_type,
      product_tier_name,
      product_delivery_type,
      product_ranking,
      service_type,
      unit_of_measure,
      mrr,
      arr,
      quantity,
      is_arpu,
      is_licensed_user,
      parent_account_cohort_month,
      months_since_parent_account_cohort_start,
      arr_band_calc,
      parent_crm_account_employee_count_band
    FROM rpt_arr_snapshot_combined_5th_calendar_day
    WHERE arr_month >= '2024-03-01'
    
)

,segment_ranking as (
   SELECT 
  *,
  (CASE WHEN parent_crm_account_sales_segment='Large' THEN 4
        WHEN parent_crm_account_sales_segment='Mid-Market' THEN 3
        WHEN parent_crm_account_sales_segment='SMB' THEN 2
        WHEN parent_crm_account_sales_segment='PubSec' THEN 1 End) as Segment_ranking

FROM unioned
)

,segment_maxed as (
  Select dim_parent_crm_account_id, 
  max(Segment_ranking) as Segment_ranked ,
    (CASE WHEN Segment_ranked=4 THEN 'Large' 
          WHEN Segment_ranked=3 THEN 'Mid-Market'
          WHEN Segment_ranked=2 THEN 'SMB'
          WHEN Segment_ranked=1 THEN 'PubSec' End) as segment 
     from segment_ranking
     group by 1
)

,final as (
Select 
  unioned.*,
  segment_maxed.segment as segment_modified
from unioned  
left join segment_maxed
on unioned.dim_parent_crm_account_id=segment_maxed.dim_parent_crm_account_id

)

Select * 
from final
