{{ config(materialized='table') }}

{{ simple_cte([
    ('rpt_crm_opportunity_pipeline_snapshot', 'rpt_crm_opportunity_pipeline_snapshot'),
    ('dim_date', 'dim_date')
    ('rpt_crm_opportunity_pipeline_snapshot', 'rpt_crm_opportunity_pipeline_snapshot'),
    ('dim_date', 'dim_date')
  ]) 
}}

-- Create a daily spine for all dates we want to track pacing
, date_spine AS (
  SELECT
    date_day                                                                                                                                  AS snapshot_date,
    fiscal_year                                                                                                                               AS snapshot_fiscal_year,
    fiscal_quarter                                                                                                                            AS snapshot_fiscal_quarter,
    fiscal_quarter_name_fy                                                                                                                    AS snapshot_fiscal_quarter_name_fy,
    day_of_fiscal_quarter_normalised                                                                                                          AS snapshot_day_of_fiscal_quarter,
    day_of_fiscal_year                                                                                                                        AS snapshot_day_of_fiscal_year
    date_day                                                                                                                                  AS snapshot_date,
    fiscal_year                                                                                                                               AS snapshot_fiscal_year,
    fiscal_quarter                                                                                                                            AS snapshot_fiscal_quarter,
    fiscal_quarter_name_fy                                                                                                                    AS snapshot_fiscal_quarter_name_fy,
    day_of_fiscal_quarter_normalised                                                                                                          AS snapshot_day_of_fiscal_quarter,
    day_of_fiscal_year                                                                                                                        AS snapshot_day_of_fiscal_year
  FROM dim_date
  WHERE date_day BETWEEN '2023-02-01' AND CURRENT_DATE - 1
),

-- Base opportunity data with pre-calculated conditions and date flags
base_opportunities AS (
  SELECT
    rpt_crm_opportunity_pipeline_snapshot.dim_crm_opportunity_id,
    rpt_crm_opportunity_pipeline_snapshot.report_geo,
    rpt_crm_opportunity_pipeline_snapshot.report_region,
    rpt_crm_opportunity_pipeline_snapshot.report_area,
    rpt_crm_opportunity_pipeline_snapshot.report_segment,
    rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name,
    rpt_crm_opportunity_pipeline_snapshot.order_type,
    rpt_crm_opportunity_pipeline_snapshot.order_type_grouped,
    rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr,
    rpt_crm_opportunity_pipeline_snapshot.new_logo_count,
    rpt_crm_opportunity_pipeline_snapshot.combined_deal_count_snapshot,
    rpt_crm_opportunity_pipeline_snapshot.net_arr_live,
    rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created,
    rpt_crm_opportunity_pipeline_snapshot.is_booked_net_arr,
    rpt_crm_opportunity_pipeline_snapshot.opp_row_num,
    rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity,
    rpt_crm_opportunity_pipeline_snapshot.opportunity_category,
    rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name,
    rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter,
    rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year,
    rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year,
    rpt_crm_opportunity_pipeline_snapshot.close_fiscal_quarter_name,
    rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_quarter,
    rpt_crm_opportunity_pipeline_snapshot.close_fiscal_year,
    rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_year,
    date_spine.snapshot_date,
    date_spine.snapshot_fiscal_year,
    date_spine.snapshot_fiscal_quarter,
    date_spine.snapshot_fiscal_quarter_name_fy,
    date_spine.snapshot_day_of_fiscal_quarter,
    date_spine.snapshot_day_of_fiscal_year,
    
    -- Pre-calculate commonly used flags to avoid repetition
    IFF(rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = TRUE, 1, 0)                                                          AS is_pipeline_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.is_booked_net_arr = TRUE 
        AND rpt_crm_opportunity_pipeline_snapshot.opp_row_num = 1, TRUE, FALSE)                                                               AS is_booking_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0, TRUE, FALSE)                                                               AS is_new_logo,
    rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity                                                                                  AS is_mgp,
    IFF(rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name = 'SDR Generated' 
        AND rpt_crm_opportunity_pipeline_snapshot.opportunity_category != 'Credit', TRUE, FALSE)                                              AS is_sdr_generated,
    
    -- Pipeline date flags
    IFF(rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
        AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter,
        TRUE, FALSE)                                                                                                                          AS is_qtd_pipeline_eligible,
        AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter,
        TRUE, FALSE)                                                                                                                          AS is_qtd_pipeline_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
        AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year, 
        TRUE, FALSE)                                                                                                                          AS is_ytd_pipeline_eligible,
        AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year, 
        TRUE, FALSE)                                                                                                                          AS is_ytd_pipeline_eligible,
    
    -- Close date flags  
    IFF(rpt_crm_opportunity_pipeline_snapshot.close_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
        AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter, 
        TRUE, FALSE)                                                                                                                          AS is_qtd_close_eligible,
        AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter, 
        TRUE, FALSE)                                                                                                                          AS is_qtd_close_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.close_fiscal_year = date_spine.snapshot_fiscal_year
        AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year, 
        TRUE, FALSE)                                                                                                                          AS is_ytd_close_eligible
        AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year, 
        TRUE, FALSE)                                                                                                                          AS is_ytd_close_eligible
        
  FROM rpt_crm_opportunity_pipeline_snapshot
  CROSS JOIN date_spine
),

-- Consolidated metrics with aggregations
consolidated_metrics AS (
  SELECT
    base_opportunities.snapshot_date,
    base_opportunities.snapshot_fiscal_year,
    base_opportunities.snapshot_fiscal_quarter,
    base_opportunities.snapshot_fiscal_quarter_name_fy,
    base_opportunities.snapshot_day_of_fiscal_quarter,
    base_opportunities.snapshot_day_of_fiscal_year,
    base_opportunities.report_geo,
    base_opportunities.report_region,
    base_opportunities.report_area,
    base_opportunities.report_segment,
    base_opportunities.sales_qualified_source_name,
    base_opportunities.order_type,
    base_opportunities.order_type_grouped,
    
    -- QTD Pipeline Metrics
    COUNT(DISTINCT CASE 
      WHEN base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.dim_crm_opportunity_id END)                                                                                     AS qtd_pipeline_generated_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS qtd_pipeline_generated_net_arr,
    
    -- YTD Pipeline Metrics
    COUNT(DISTINCT CASE 
      WHEN base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.dim_crm_opportunity_id END)                                                                                     AS ytd_pipeline_generated_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS ytd_pipeline_generated_net_arr,
    
    -- QTD First Order SAO Metrics
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.new_logo_count ELSE 0 END)                                                                                      AS qtd_first_order_sao_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS qtd_first_order_sao_net_arr,
    
    -- YTD First Order SAO Metrics
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.new_logo_count ELSE 0 END)                                                                                      AS ytd_first_order_sao_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS ytd_first_order_sao_pipeline,
    
    -- QTD MGP Metrics
    SUM(CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.combined_deal_count_snapshot ELSE 0 END)                                                                        AS qtd_mgp_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS qtd_mgp_net_arr,
    
    -- YTD MGP Metrics
    COUNT(DISTINCT CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.dim_crm_opportunity_id END)                                                                                     AS ytd_mgp_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS ytd_mgp_net_arr,
    
    -- QTD MGP SAO Metrics (using SUM DISTINCT for count)
    SUM(DISTINCT CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.combined_deal_count_snapshot END)                                                                               AS qtd_mgp_sao_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS qtd_mgp_sao_net_arr,
    
    -- YTD MGP SAO Metrics (using SUM for count to match original)
    SUM(CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.combined_deal_count_snapshot ELSE 0 END)                                                                        AS ytd_mgp_sao_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_mgp = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS ytd_mgp_sao_net_arr,
    
    -- QTD SDR First Order SAO Metrics
    SUM(CASE 
      WHEN base_opportunities.is_sdr_generated = TRUE 
        AND base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.new_logo_count ELSE 0 END)                                                                                      AS qtd_sdr_first_order_sao_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_sdr_generated = TRUE 
        AND base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_qtd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS qtd_sdr_first_order_pipeline,
    
    -- YTD SDR First Order SAO Metrics
    SUM(CASE 
      WHEN base_opportunities.is_sdr_generated = TRUE 
        AND base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.new_logo_count ELSE 0 END)                                                                                      AS ytd_sdr_first_order_sao_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_sdr_generated = TRUE 
        AND base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_pipeline_eligible = TRUE 
        AND base_opportunities.is_ytd_pipeline_eligible = TRUE
      THEN base_opportunities.pipeline_net_arr ELSE 0 END)                                                                                    AS ytd_sdr_first_order_sao_net_arr,
    
    -- QTD New Logos (Closed) Metrics
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_booking_eligible = TRUE 
        AND base_opportunities.is_qtd_close_eligible = TRUE
      THEN base_opportunities.new_logo_count ELSE 0 END)                                                                                      AS qtd_new_logos_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_booking_eligible = TRUE 
        AND base_opportunities.is_qtd_close_eligible = TRUE
      THEN base_opportunities.net_arr_live ELSE 0 END)                                                                                        AS qtd_new_logos_net_arr,
    
    -- YTD New Logos (Closed) Metrics
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_booking_eligible = TRUE 
        AND base_opportunities.is_ytd_close_eligible = TRUE
      THEN base_opportunities.new_logo_count ELSE 0 END)                                                                                      AS ytd_new_logos_count,
      
    SUM(CASE 
      WHEN base_opportunities.is_new_logo = TRUE 
        AND base_opportunities.is_booking_eligible = TRUE 
        AND base_opportunities.is_ytd_close_eligible = TRUE
      THEN base_opportunities.net_arr_live ELSE 0 END)                                                                                        AS ytd_new_logos_net_arr

  FROM base_opportunities
  {{ dbt_utils.group_by(13) }}
)

SELECT 
  snapshot_date,
  snapshot_fiscal_year,
  snapshot_fiscal_quarter,
  snapshot_fiscal_quarter_name_fy,
  snapshot_day_of_fiscal_quarter,
  snapshot_day_of_fiscal_year,
  COALESCE(report_geo, 'UNKNOWN')                                                                                                             AS report_geo,
  COALESCE(report_region, 'UNKNOWN')                                                                                                          AS report_region,
  COALESCE(report_area, 'UNKNOWN')                                                                                                            AS report_area,
  COALESCE(report_segment, 'UNKNOWN')                                                                                                         AS report_segment,
  COALESCE(sales_qualified_source_name, 'UNKNOWN')                                                                                            AS sales_qualified_source_name,
  COALESCE(order_type, 'UNKNOWN')                                                                                                             AS order_type,
  COALESCE(order_type_grouped, 'UNKNOWN')                                                                                                     AS order_type_grouped,
  COALESCE(report_geo, 'UNKNOWN')                                                                                                             AS report_geo,
  COALESCE(report_region, 'UNKNOWN')                                                                                                          AS report_region,
  COALESCE(report_area, 'UNKNOWN')                                                                                                            AS report_area,
  COALESCE(report_segment, 'UNKNOWN')                                                                                                         AS report_segment,
  COALESCE(sales_qualified_source_name, 'UNKNOWN')                                                                                            AS sales_qualified_source_name,
  COALESCE(order_type, 'UNKNOWN')                                                                                                             AS order_type,
  COALESCE(order_type_grouped, 'UNKNOWN')                                                                                                     AS order_type_grouped,
  
  -- Pipeline metrics
  qtd_pipeline_generated_count,
  qtd_pipeline_generated_net_arr,
  ytd_pipeline_generated_count,
  ytd_pipeline_generated_net_arr,
  
  -- First Order SAO metrics
  qtd_first_order_sao_count,
  qtd_first_order_sao_net_arr,
  ytd_first_order_sao_count,
  ytd_first_order_sao_pipeline,
  
  -- MGP metrics
  qtd_mgp_count,
  qtd_mgp_net_arr,
  ytd_mgp_count,
  ytd_mgp_net_arr,
  
  -- MGP SAO metrics 
  qtd_mgp_sao_count,
  qtd_mgp_sao_net_arr,
  ytd_mgp_sao_count,
  ytd_mgp_sao_net_arr,
  
  -- SDR First Order SAO metrics
  qtd_sdr_first_order_sao_count,
  qtd_sdr_first_order_pipeline,
  ytd_sdr_first_order_sao_count,
  ytd_sdr_first_order_sao_net_arr,
  
  -- New Logos metrics
  qtd_new_logos_count,
  qtd_new_logos_net_arr,
  ytd_new_logos_count,
  ytd_new_logos_net_arr
FROM consolidated_metrics
