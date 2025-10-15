{{ config(materialized='table') }}

{{ simple_cte([
    ('rpt_crm_opportunity_pipeline_snapshot', 'rpt_crm_opportunity_pipeline_snapshot'),
    ('dim_date', 'dim_date'),
    ('mart_sales_funnel_target_daily', 'mart_sales_funnel_target_daily'),
    ('rpt_mgp_fy_targets', 'rpt_mgp_fy_targets'),
    ('rpt_mql_fy_targets', 'rpt_mql_fy_targets'),
    ('mart_crm_person', 'mart_crm_person')
  ]) 
}}

-- Create a daily spine for all dates we want to track pacing
, date_spine AS (
  SELECT
    date_day                                                    AS snapshot_date,
    fiscal_year                                                 AS snapshot_fiscal_year,
    fiscal_quarter                                              AS snapshot_fiscal_quarter,
    fiscal_quarter_name_fy                                      AS snapshot_fiscal_quarter_name_fy,
    day_of_fiscal_quarter_normalised                            AS snapshot_day_of_fiscal_quarter,
    day_of_fiscal_year                                          AS snapshot_day_of_fiscal_year
  FROM dim_date
  WHERE date_day BETWEEN '2023-02-01' AND CURRENT_DATE - 1
),

-- Calculate full quarter days for MGP allocation
days_in_quarter AS (
  SELECT 
    fiscal_quarter_name_fy,
    COUNT(DISTINCT date_day) as total_days_in_quarter
  FROM dim_date
  GROUP BY 1
),

-- Targets with standardized fields
targets AS (
  SELECT
    mart_sales_funnel_target_daily.target_date                  AS snapshot_date,
    mart_sales_funnel_target_daily.fiscal_year                  AS snapshot_fiscal_year,
    mart_sales_funnel_target_daily.fiscal_quarter_name_fy       AS snapshot_fiscal_quarter_name_fy,
    dim_date.day_of_fiscal_quarter_normalised                   AS snapshot_day_of_fiscal_quarter,
    dim_date.day_of_fiscal_year                                 AS snapshot_day_of_fiscal_year,
    COALESCE(crm_user_geo, 'UNKNOWN')                           AS report_geo,
    COALESCE(crm_user_region, 'UNKNOWN')                        AS report_region,
    COALESCE(crm_user_area, 'UNKNOWN')                          AS report_area,
    COALESCE(crm_user_sales_segment, 'UNKNOWN')                 AS report_segment,
    COALESCE(sales_qualified_source_name, 'UNKNOWN')            AS sales_qualified_source_name,
    COALESCE(order_type_name, 'UNKNOWN')                        AS order_type,
    COALESCE(order_type_grouped, 'UNKNOWN')                     AS order_type_grouped,
    
    SUM(CASE WHEN kpi_name = 'Net ARR Pipeline Created' THEN daily_allocated_target ELSE 0 END) AS daily_pipeline_target,
    SUM(CASE WHEN kpi_name = 'Stage 1 Opportunities' THEN daily_allocated_target ELSE 0 END) AS daily_sao_target,
    SUM(CASE WHEN kpi_name = 'New Logos' THEN daily_allocated_target ELSE 0 END) AS daily_new_logo_target,
    SUM(CASE WHEN kpi_name = 'Net ARR' THEN daily_allocated_target ELSE 0 END) AS daily_bookings_target,
    
    SUM(CASE WHEN kpi_name = 'Net ARR Pipeline Created' THEN qtd_allocated_target ELSE 0 END) AS qtd_pipeline_target,
    SUM(CASE WHEN kpi_name = 'Stage 1 Opportunities' THEN qtd_allocated_target ELSE 0 END) AS qtd_sao_target,
    SUM(CASE WHEN kpi_name = 'New Logos' THEN qtd_allocated_target ELSE 0 END) AS qtd_new_logo_target,
    SUM(CASE WHEN kpi_name = 'Net ARR' THEN qtd_allocated_target ELSE 0 END) AS qtd_bookings_target
    
  FROM mart_sales_funnel_target_daily 
  INNER JOIN dim_date
    ON mart_sales_funnel_target_daily.target_date = dim_date.date_day
  WHERE 1=1
    AND kpi_name IN ('Net ARR Pipeline Created','Stage 1 Opportunities','New Logos','Net ARR')
  {{ dbt_utils.group_by(12) }}
),

-- MGP targets with daily allocation
mgp_targets AS (
  SELECT 
    mgp_target.fiscal_quarter_name_fy,
    dim_date.date_day                                           AS snapshot_date,
    dim_date.fiscal_year                                        AS snapshot_fiscal_year,
    dim_date.fiscal_quarter                                     AS snapshot_fiscal_quarter,
    dim_date.fiscal_quarter_name_fy                             AS snapshot_fiscal_quarter_name_fy,
    dim_date.day_of_fiscal_quarter_normalised                   AS snapshot_day_of_fiscal_quarter,
    dim_date.day_of_fiscal_year                                 AS snapshot_day_of_fiscal_year,
    
    COALESCE(mgp_target.geo, 'UNKNOWN')                         AS report_geo,
    COALESCE(mgp_target.region, 'UNKNOWN')                      AS report_region,
    'UNKNOWN'                                                   AS report_area,
    'UNKNOWN'                                                   AS report_segment,
    COALESCE(mgp_target.sales_qualified_source_name, 'UNKNOWN') AS sales_qualified_source_name,
    COALESCE(mgp_target.order_type, 'UNKNOWN')                  AS order_type,
    'UNKNOWN'                                                   AS order_type_grouped,
    
    mgp_target.marketing_generated_pipeline_target             AS quarterly_mgp_target,
    mgp_target.marketing_generated_pipeline_target / days_in_quarter.total_days_in_quarter AS daily_mgp_target,
    SUM(mgp_target.marketing_generated_pipeline_target / days_in_quarter.total_days_in_quarter) 
    OVER (
      PARTITION BY mgp_target.fiscal_quarter_name_fy, mgp_target.geo, mgp_target.region, mgp_target.sales_qualified_source_name, mgp_target.order_type
      ORDER BY dim_date.date_day 
      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS qtd_mgp_target
    
  FROM rpt_mgp_fy_targets mgp_target
  JOIN days_in_quarter
    ON mgp_target.fiscal_quarter_name_fy = days_in_quarter.fiscal_quarter_name_fy
  JOIN dim_date
    ON dim_date.fiscal_quarter_name_fy = mgp_target.fiscal_quarter_name_fy
),


-- MQL targets with daily allocation
mql_targets AS (
  SELECT 
    mql_target.fiscal_quarter,  
    dim_date.date_day                                           AS snapshot_date,
    dim_date.fiscal_year                                        AS snapshot_fiscal_year,
    dim_date.fiscal_quarter                                     AS snapshot_fiscal_quarter,
    dim_date.fiscal_quarter_name_fy                             AS snapshot_fiscal_quarter_name_fy,
    dim_date.day_of_fiscal_quarter_normalised                   AS snapshot_day_of_fiscal_quarter,
    dim_date.day_of_fiscal_year                                 AS snapshot_day_of_fiscal_year,
    
    COALESCE(mql_target.report_geo, 'UNKNOWN')                  AS report_geo,
    'UNKNOWN'                                                   AS report_region,
    'UNKNOWN'                                                   AS report_area,
    'UNKNOWN'                                                   AS report_segment,
    'UNKNOWN'                                                   AS sales_qualified_source_name,
    'First Order'                                               AS order_type,
    'UNKNOWN'                                                   AS order_type_grouped,
    
    SUM(mql_target.mql_target)                                         AS quarterly_mql_target,
    SUM(mql_target.mql_target / days_in_quarter.total_days_in_quarter) AS daily_mql_target,
    SUM(SUM(mql_target.mql_target / days_in_quarter.total_days_in_quarter)) 
    OVER (
      PARTITION BY mql_target.fiscal_quarter, 
                   COALESCE(mql_target.report_geo, 'UNKNOWN')
      ORDER BY dim_date.date_day 
      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS qtd_mql_target
    
  FROM RPT_MQL_FY_TARGETS mql_target
  JOIN days_in_quarter
    ON mql_target.fiscal_quarter = days_in_quarter.fiscal_quarter_name_fy
  JOIN dim_date
    ON dim_date.fiscal_quarter_name_fy = mql_target.fiscal_quarter
  GROUP BY 1,2,3,4,5,6,7,8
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
    IFF(rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = TRUE, 1, 0) AS is_pipeline_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.is_booked_net_arr = TRUE 
        AND rpt_crm_opportunity_pipeline_snapshot.opp_row_num = 1, TRUE, FALSE) AS is_booking_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0, TRUE, FALSE) AS is_new_logo,
    rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity    AS is_mgp,
    IFF(rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name = 'SDR Generated' 
        AND rpt_crm_opportunity_pipeline_snapshot.opportunity_category != 'Credit', TRUE, FALSE) AS is_sdr_generated,
    
    -- Pipeline date flags
    IFF(rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
        AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter,
        TRUE, FALSE)                                            AS is_qtd_pipeline_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
        AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year, 
        TRUE, FALSE)                                            AS is_ytd_pipeline_eligible,
    
    -- Close date flags  
    IFF(rpt_crm_opportunity_pipeline_snapshot.close_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
        AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter, 
        TRUE, FALSE)                                            AS is_qtd_close_eligible,
    IFF(rpt_crm_opportunity_pipeline_snapshot.close_fiscal_year = date_spine.snapshot_fiscal_year
        AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year, 
        TRUE, FALSE)                                            AS is_ytd_close_eligible
        
  FROM rpt_crm_opportunity_pipeline_snapshot
  CROSS JOIN date_spine
),

-- Base MQL data with pre-calculated conditions and date flags
base_mqls AS (
  SELECT
    mart_crm_person.dim_crm_person_id,
    mart_crm_person.report_person_geo                           AS report_geo,
    mart_crm_person.report_person_region                        AS report_region,
    mart_crm_person.report_person_area                          AS report_area,
    mart_crm_person.report_person_sales_segment                 AS report_segment,
    mart_crm_person.report_person_order_type,
    mart_crm_person.mql_date_first_pt,
    date_spine.snapshot_date,
    date_spine.snapshot_fiscal_year,
    date_spine.snapshot_fiscal_quarter,
    date_spine.snapshot_fiscal_quarter_name_fy,
    date_spine.snapshot_day_of_fiscal_quarter,
    date_spine.snapshot_day_of_fiscal_year,
    
    -- MQL date flags
    IFF(mart_crm_person.mql_fiscal_quarter_name_fy = date_spine.snapshot_fiscal_quarter_name_fy
        AND mart_crm_person.mql_day_of_fiscal_quarter_normalised <= date_spine.snapshot_day_of_fiscal_quarter,
        TRUE, FALSE)                                            AS is_qtd_mql_eligible,

    IFF(dim_date.fiscal_year = date_spine.snapshot_fiscal_year
        AND mart_crm_person.mql_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year, 
        TRUE, FALSE)                                            AS is_ytd_mql_eligible

  FROM mart_crm_person
  INNER JOIN dim_date
    ON mart_crm_person.mql_fiscal_quarter_name_fy = dim_date.fiscal_quarter_name_fy
  CROSS JOIN date_spine
  WHERE mart_crm_person.is_sales_dev_worked_mql = TRUE
    AND mart_crm_person.is_mid_market_plus = TRUE
    AND mart_crm_person.report_person_order_type = 'First Order'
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
),

consolidated_mqls AS (
  SELECT
    base_mqls.snapshot_date,
    base_mqls.snapshot_fiscal_year,
    base_mqls.snapshot_fiscal_quarter,
    base_mqls.snapshot_fiscal_quarter_name_fy,
    base_mqls.snapshot_day_of_fiscal_quarter,
    base_mqls.snapshot_day_of_fiscal_year,
    base_mqls.report_geo,
    base_mqls.report_region,
    base_mqls.report_area,
    base_mqls.report_segment,
    base_mqls.report_person_order_type,
    
    -- QTD MQL Metrics
    COUNT(DISTINCT CASE 
      WHEN base_mqls.is_qtd_mql_eligible = 1
      THEN base_mqls.dim_crm_person_id END)                     AS qtd_mql_count,

    -- YTD MQL Metrics
    COUNT(DISTINCT CASE 
      WHEN base_mqls.is_ytd_mql_eligible = 1
      THEN base_mqls.dim_crm_person_id END)                     AS ytd_mql_count,

  FROM base_mqls
  {{ dbt_utils.group_by(11) }}
),

-- Combine opportunities with targets using FULL OUTER JOIN
opportunities_with_targets AS (
  SELECT 
    COALESCE(consolidated_metrics.snapshot_date, targets.snapshot_date)                               AS snapshot_date,
    COALESCE(consolidated_metrics.snapshot_fiscal_year, targets.snapshot_fiscal_year)                 AS snapshot_fiscal_year,
    consolidated_metrics.snapshot_fiscal_quarter                                                      AS snapshot_fiscal_quarter,
    COALESCE(consolidated_metrics.snapshot_fiscal_quarter_name_fy, targets.snapshot_fiscal_quarter_name_fy) AS snapshot_fiscal_quarter_name_fy,
    COALESCE(consolidated_metrics.snapshot_day_of_fiscal_quarter,targets.snapshot_day_of_fiscal_quarter)    AS snapshot_day_of_fiscal_quarter,
    COALESCE(consolidated_metrics.snapshot_day_of_fiscal_year,targets.snapshot_day_of_fiscal_year)          AS snapshot_day_of_fiscal_year,
    COALESCE(consolidated_metrics.report_geo, targets.report_geo, 'UNKNOWN')                          AS report_geo,
    COALESCE(consolidated_metrics.report_region, targets.report_region, 'UNKNOWN')                    AS report_region,
    COALESCE(consolidated_metrics.report_area, targets.report_area, 'UNKNOWN')                        AS report_area,
    COALESCE(consolidated_metrics.report_segment, targets.report_segment, 'UNKNOWN')                  AS report_segment,
    COALESCE(consolidated_metrics.sales_qualified_source_name, targets.sales_qualified_source_name, 'UNKNOWN') AS sales_qualified_source_name,
    COALESCE(consolidated_metrics.order_type, targets.order_type, 'UNKNOWN')                          AS order_type,
    COALESCE(consolidated_metrics.order_type_grouped, targets.order_type_grouped, 'UNKNOWN')          AS order_type_grouped,
    
    -- Pipeline metrics
    consolidated_metrics.qtd_pipeline_generated_count,
    consolidated_metrics.qtd_pipeline_generated_net_arr,
    consolidated_metrics.ytd_pipeline_generated_count,
    consolidated_metrics.ytd_pipeline_generated_net_arr,
    
    -- First Order SAO metrics
    consolidated_metrics.qtd_first_order_sao_count,
    consolidated_metrics.qtd_first_order_sao_net_arr,
    consolidated_metrics.ytd_first_order_sao_count,
    consolidated_metrics.ytd_first_order_sao_pipeline,
    
    -- MGP metrics
    consolidated_metrics.qtd_mgp_count,
    consolidated_metrics.qtd_mgp_net_arr,
    consolidated_metrics.ytd_mgp_count,
    consolidated_metrics.ytd_mgp_net_arr,
    
    -- MGP SAO metrics 
    consolidated_metrics.qtd_mgp_sao_count,
    consolidated_metrics.qtd_mgp_sao_net_arr,
    consolidated_metrics.ytd_mgp_sao_count,
    consolidated_metrics.ytd_mgp_sao_net_arr,
    
    -- SDR First Order SAO metrics
    consolidated_metrics.qtd_sdr_first_order_sao_count,
    consolidated_metrics.qtd_sdr_first_order_pipeline,
    consolidated_metrics.ytd_sdr_first_order_sao_count,
    consolidated_metrics.ytd_sdr_first_order_sao_net_arr,
    
    -- New Logos metrics
    consolidated_metrics.qtd_new_logos_count,
    consolidated_metrics.qtd_new_logos_net_arr,
    consolidated_metrics.ytd_new_logos_count,
    consolidated_metrics.ytd_new_logos_net_arr,
    
    -- Target metrics
    targets.daily_pipeline_target,
    targets.daily_sao_target,
    targets.daily_new_logo_target,
    targets.daily_bookings_target,
    targets.qtd_pipeline_target,
    targets.qtd_sao_target,
    targets.qtd_new_logo_target,
    targets.qtd_bookings_target
    
  FROM consolidated_metrics
  FULL OUTER JOIN targets
    ON consolidated_metrics.snapshot_date = targets.snapshot_date
    AND consolidated_metrics.report_geo = targets.report_geo
    AND consolidated_metrics.report_region = targets.report_region
    AND consolidated_metrics.report_area = targets.report_area
    AND consolidated_metrics.report_segment = targets.report_segment
    AND consolidated_metrics.sales_qualified_source_name = targets.sales_qualified_source_name
    AND consolidated_metrics.order_type_grouped = targets.order_type_grouped
    AND consolidated_metrics.order_type = targets.order_type
),

combined_mqls_and_targets AS (
  SELECT
    snapshot_date,
    snapshot_fiscal_year,
    snapshot_fiscal_quarter,
    snapshot_fiscal_quarter_name_fy,
    snapshot_day_of_fiscal_quarter,
    snapshot_day_of_fiscal_year,
    report_geo,
    report_region,
    report_area,
    report_segment,
    report_person_order_type                                    AS order_type,
    'UNKNOWN'                                                   AS order_type_grouped,
    'UNKNOWN'                                                   AS sales_qualified_source_name,
    
    qtd_mql_count,
    ytd_mql_count,
    NULL                                                        AS quarterly_mql_target,
    NULL                                                        AS daily_mql_target,
    NULL                                                        AS qtd_mql_target
    
  FROM consolidated_mqls
  
  UNION ALL
  
  -- MQL Targets
  SELECT
    snapshot_date,
    snapshot_fiscal_year,
    snapshot_fiscal_quarter,
    snapshot_fiscal_quarter_name_fy,
    snapshot_day_of_fiscal_quarter,
    snapshot_day_of_fiscal_year,
    report_geo,
    report_region,
    report_area,
    report_segment,
    order_type,
    order_type_grouped,
    sales_qualified_source_name,
    
    NULL                                                        AS qtd_mql_count,
    NULL                                                        AS ytd_mql_count,
    quarterly_mql_target,
    daily_mql_target,
    qtd_mql_target
    
  FROM mql_targets
)
SELECT 
  snapshot_date,
  snapshot_fiscal_year,
  snapshot_fiscal_quarter,
  snapshot_fiscal_quarter_name_fy,
  snapshot_day_of_fiscal_quarter,
  snapshot_day_of_fiscal_year,
  COALESCE(report_geo, 'UNKNOWN')                               AS report_geo,
  COALESCE(report_region, 'UNKNOWN')                            AS report_region,
  COALESCE(report_area, 'UNKNOWN')                              AS report_area,
  COALESCE(report_segment, 'UNKNOWN')                           AS report_segment,
  COALESCE(sales_qualified_source_name, 'UNKNOWN')              AS sales_qualified_source_name,
  COALESCE(order_type, 'UNKNOWN')                               AS order_type,
  COALESCE(order_type_grouped, 'UNKNOWN')                       AS order_type_grouped,
  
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
  ytd_new_logos_net_arr,
  
  -- Target metrics
  daily_pipeline_target,
  daily_sao_target,
  daily_new_logo_target,
  daily_bookings_target,
  qtd_pipeline_target,
  qtd_sao_target,
  qtd_new_logo_target,
  qtd_bookings_target,
  
  -- MGP Target metrics
  NULL                                                          AS daily_mgp_target,
  NULL                                                          AS quarterly_mgp_target,
  NULL                                                          AS qtd_mgp_target,
  
  -- MQL metrics
  NULL                                                          AS qtd_mql_count,
  NULL                                                          AS ytd_mql_count,
  NULL                                                          AS quarterly_mql_target,
  NULL                                                          AS daily_mql_target,
  NULL                                                          AS qtd_mql_target

FROM opportunities_with_targets

UNION ALL

-- MGP target rows with daily granularity
SELECT 
  mgp_targets.snapshot_date,
  mgp_targets.snapshot_fiscal_year,
  mgp_targets.snapshot_fiscal_quarter,
  mgp_targets.snapshot_fiscal_quarter_name_fy,
  mgp_targets.snapshot_day_of_fiscal_quarter,
  mgp_targets.snapshot_day_of_fiscal_year,
  COALESCE(mgp_targets.report_geo, 'UNKNOWN')                   AS report_geo,
  COALESCE(mgp_targets.report_region, 'UNKNOWN')                AS report_region,
  'UNKNOWN'                                                     AS report_area,
  'UNKNOWN'                                                     AS report_segment,
  COALESCE(mgp_targets.sales_qualified_source_name, 'UNKNOWN')  AS sales_qualified_source_name,
  COALESCE(mgp_targets.order_type, 'UNKNOWN')                   AS order_type,
  'UNKNOWN'                                                     AS order_type_grouped,
  
  -- All opportunity metrics as NULL for MGP target rows
  NULL                                                          AS qtd_pipeline_generated_count,
  NULL                                                          AS qtd_pipeline_generated_net_arr,
  NULL                                                          AS ytd_pipeline_generated_count,
  NULL                                                          AS ytd_pipeline_generated_net_arr,
  NULL                                                          AS qtd_first_order_sao_count,
  NULL                                                          AS qtd_first_order_sao_net_arr,
  NULL                                                          AS ytd_first_order_sao_count,
  NULL                                                          AS ytd_first_order_sao_pipeline,
  NULL                                                          AS qtd_mgp_count,
  NULL                                                          AS qtd_mgp_net_arr,
  NULL                                                          AS ytd_mgp_count,
  NULL                                                          AS ytd_mgp_net_arr,
  NULL                                                          AS qtd_mgp_sao_count,
  NULL                                                          AS qtd_mgp_sao_net_arr,
  NULL                                                          AS ytd_mgp_sao_count,
  NULL                                                          AS ytd_mgp_sao_net_arr,
  NULL                                                          AS qtd_sdr_first_order_sao_count,
  NULL                                                          AS qtd_sdr_first_order_pipeline,
  NULL                                                          AS ytd_sdr_first_order_sao_count,
  NULL                                                          AS ytd_sdr_first_order_sao_net_arr,
  NULL                                                          AS qtd_new_logos_count,
  NULL                                                          AS qtd_new_logos_net_arr,
  NULL                                                          AS ytd_new_logos_count,
  NULL                                                          AS ytd_new_logos_net_arr,
  
  -- All detailed target metrics as NULL for MGP target rows
  NULL                                                          AS daily_pipeline_target,
  NULL                                                          AS daily_sao_target,
  NULL                                                          AS daily_new_logo_target,
  NULL                                                          AS daily_bookings_target,
  NULL                                                          AS qtd_pipeline_target,
  NULL                                                          AS qtd_sao_target,
  NULL                                                          AS qtd_new_logo_target,
  NULL                                                          AS qtd_bookings_target,
  
  -- MGP Target metrics (actual values)
  mgp_targets.daily_mgp_target,
  mgp_targets.quarterly_mgp_target,
  mgp_targets.qtd_mgp_target,
  
  -- MQL metrics as NULL for MGP rows
  NULL                                                          AS qtd_mql_count,
  NULL                                                          AS ytd_mql_count,
  NULL                                                          AS quarterly_mql_target,
  NULL                                                          AS daily_mql_target,
  NULL                                                          AS qtd_mql_target
  
FROM mgp_targets

UNION ALL

-- MQL rows with daily granularity
SELECT 
  snapshot_date,
  snapshot_fiscal_year,
  snapshot_fiscal_quarter,
  snapshot_fiscal_quarter_name_fy,
  snapshot_day_of_fiscal_quarter,
  snapshot_day_of_fiscal_year,
  COALESCE(report_geo, 'UNKNOWN')                               AS report_geo,
  COALESCE(report_region, 'UNKNOWN')                            AS report_region,
  COALESCE(report_area, 'UNKNOWN')                              AS report_area,
  COALESCE(report_segment, 'UNKNOWN')                           AS report_segment,
  COALESCE(sales_qualified_source_name, 'UNKNOWN')              AS sales_qualified_source_name,
  COALESCE(order_type, 'UNKNOWN')                               AS order_type,
  COALESCE(order_type_grouped, 'UNKNOWN')                       AS order_type_grouped,
  
  -- All opportunity metrics as NULL for MQL rows
  NULL                                                          AS qtd_pipeline_generated_count,
  NULL                                                          AS qtd_pipeline_generated_net_arr,
  NULL                                                          AS ytd_pipeline_generated_count,
  NULL                                                          AS ytd_pipeline_generated_net_arr,
  NULL                                                          AS qtd_first_order_sao_count,
  NULL                                                          AS qtd_first_order_sao_net_arr,
  NULL                                                          AS ytd_first_order_sao_count,
  NULL                                                          AS ytd_first_order_sao_pipeline,
  NULL                                                          AS qtd_mgp_count,
  NULL                                                          AS qtd_mgp_net_arr,
  NULL                                                          AS ytd_mgp_count,
  NULL                                                          AS ytd_mgp_net_arr,
  NULL                                                          AS qtd_mgp_sao_count,
  NULL                                                          AS qtd_mgp_sao_net_arr,
  NULL                                                          AS ytd_mgp_sao_count,
  NULL                                                          AS ytd_mgp_sao_net_arr,
  NULL                                                          AS qtd_sdr_first_order_sao_count,
  NULL                                                          AS qtd_sdr_first_order_pipeline,
  NULL                                                          AS ytd_sdr_first_order_sao_count,
  NULL                                                          AS ytd_sdr_first_order_sao_net_arr,
  NULL                                                          AS qtd_new_logos_count,
  NULL                                                          AS qtd_new_logos_net_arr,
  NULL                                                          AS ytd_new_logos_count,
  NULL                                                          AS ytd_new_logos_net_arr,
  
  -- All other target metrics as NULL for MQL rows
  NULL                                                          AS daily_pipeline_target,
  NULL                                                          AS daily_sao_target,
  NULL                                                          AS daily_new_logo_target,
  NULL                                                          AS daily_bookings_target,
  NULL                                                          AS qtd_pipeline_target,
  NULL                                                          AS qtd_sao_target,
  NULL                                                          AS qtd_new_logo_target,
  NULL                                                          AS qtd_bookings_target,
  
  -- MGP Target metrics as NULL for MQL rows
  NULL                                                          AS daily_mgp_target,
  NULL                                                          AS quarterly_mgp_target,
  NULL                                                          AS qtd_mgp_target,
  
  -- MQL metrics (actual values)
  qtd_mql_count,
  ytd_mql_count,
  quarterly_mql_target,
  daily_mql_target,
  qtd_mql_target
  
FROM combined_mqls_and_targets