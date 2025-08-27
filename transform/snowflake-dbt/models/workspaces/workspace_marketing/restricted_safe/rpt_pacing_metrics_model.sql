
{{ config(materialized='table') }}

{{ simple_cte([
    ('rpt_crm_opportunity_pipeline_snapshot','rpt_crm_opportunity_pipeline_snapshot'),
    ('dim_date','dim_date')
  ]) 
}}


WITH date_spine AS (
  --Create a daily spine for all dates we want to track pacing
  SELECT
    date_day                           AS snapshot_date,
    fiscal_year                        AS snapshot_fiscal_year,
    fiscal_quarter                     AS snapshot_fiscal_quarter,
    fiscal_quarter_name_fy             AS snapshot_fiscal_quarter_name_fy,
    day_of_fiscal_quarter_normalised   AS snapshot_day_of_fiscal_quarter,
    day_of_fiscal_year                 AS snapshot_day_of_fiscal_year
  FROM dim_date
  WHERE date_day BETWEEN '2023-02-01' AND CURRENT_DATE-1
    --AND day_of_fiscal_quarter_normalised > 0  --Exclude day 0

),

--Pipeline metrics joined to date spine on pipeline_created_date
pipeline_metrics AS (
  SELECT
    date_spine.snapshot_date,
    date_spine.snapshot_fiscal_year,
    date_spine.snapshot_fiscal_quarter,
    date_spine.snapshot_fiscal_quarter_name_fy,
    date_spine.snapshot_day_of_fiscal_quarter,
    date_spine.snapshot_day_of_fiscal_year,
    rpt_crm_opportunity_pipeline_snapshot.report_geo,
    rpt_crm_opportunity_pipeline_snapshot.report_region,
    rpt_crm_opportunity_pipeline_snapshot.report_area,
    rpt_crm_opportunity_pipeline_snapshot.report_segment,
    rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name,
    rpt_crm_opportunity_pipeline_snapshot.order_type,
    rpt_crm_opportunity_pipeline_snapshot.order_type_grouped,
    
    --QTD Pipeline metrics
    COUNT(DISTINCT 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.dim_crm_opportunity_id
      END
    )                                                          AS qtd_pipeline_generated_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS qtd_pipeline_generated_net_arr,
    
    --YTD Pipeline metrics
    COUNT(DISTINCT 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
      END
    )                                                          AS ytd_pipeline_generated_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS ytd_pipeline_generated_net_arr,
    
    --First Order SAO metrics
    SUM( 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count
      END
    )                                                          AS qtd_first_order_sao_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS qtd_first_order_sao_pipeline,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count
      END
    )                                                          AS ytd_first_order_sao_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS ytd_first_order_sao_pipeline,
    
    --Marketing Generated Pipeline metrics
    SUM( 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.combined_deal_count_snapshot
      END
    )                                                          AS qtd_mgp_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS qtd_mgp_net_arr,
    
    COUNT(DISTINCT 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.dim_crm_opportunity_id
      END
    )                                                          AS ytd_mgp_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS ytd_mgp_net_arr,
    
    --SDR First Order SAO metrics
    SUM(DISTINCT 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name = 'SDR Generated' 
          AND rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0
          AND rpt_crm_opportunity_pipeline_snapshot.opportunity_category != 'Credit'
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count
      END
    )                                                          AS qtd_sdr_first_order_sao_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name = 'SDR Generated' 
          AND rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0
          AND rpt_crm_opportunity_pipeline_snapshot.opportunity_category != 'Credit'
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS qtd_sdr_first_order_pipeline,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name = 'SDR Generated' 
          AND rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0
          AND rpt_crm_opportunity_pipeline_snapshot.opportunity_category != 'Credit'
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count
      END
    )                                                          AS ytd_sdr_first_order_sao_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name = 'SDR Generated' 
          AND rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0
          AND rpt_crm_opportunity_pipeline_snapshot.opportunity_category != 'Credit'
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS ytd_sdr_first_order_pipeline,
    
    --Marketing Generated Pipeline SAO metrics (same as MGP but showing SAO nomenclature)
    SUM(DISTINCT 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.combined_deal_count_snapshot
      END
    )                                                          AS qtd_mgp_sao_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS qtd_mgp_sao_net_arr,
    
    SUM( 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.combined_deal_count_snapshot
      END
    )                                                          AS ytd_mgp_sao_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.is_mgp_opportunity = TRUE 
          AND rpt_crm_opportunity_pipeline_snapshot.is_net_arr_pipeline_created = 1
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_created_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.pipeline_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
        THEN rpt_crm_opportunity_pipeline_snapshot.pipeline_net_arr
        ELSE 0
      END
    )                                                          AS ytd_mgp_sao_net_arr
    
  FROM date_spine
  CROSS JOIN restricted_safe_common_mart_sales.rpt_crm_opportunity_pipeline_snapshot rpt_crm_opportunity_pipeline_snapshot
  GROUP BY
    date_spine.snapshot_date,
    date_spine.snapshot_fiscal_year,
    date_spine.snapshot_fiscal_quarter,
    date_spine.snapshot_fiscal_quarter_name_fy,
    date_spine.snapshot_day_of_fiscal_quarter,
    date_spine.snapshot_day_of_fiscal_year,
    rpt_crm_opportunity_pipeline_snapshot.report_geo,
    rpt_crm_opportunity_pipeline_snapshot.report_region,
    rpt_crm_opportunity_pipeline_snapshot.report_area,
    rpt_crm_opportunity_pipeline_snapshot.report_segment,
    rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name,
    rpt_crm_opportunity_pipeline_snapshot.order_type,
    rpt_crm_opportunity_pipeline_snapshot.order_type_grouped

),

--New Logos metrics joined to date spine on close_date
new_logos_metrics AS (
  SELECT
    date_spine.snapshot_date,
    date_spine.snapshot_fiscal_year,
    date_spine.snapshot_fiscal_quarter,
    date_spine.snapshot_fiscal_quarter_name_fy,
    date_spine.snapshot_day_of_fiscal_quarter,
    date_spine.snapshot_day_of_fiscal_year,
    rpt_crm_opportunity_pipeline_snapshot.report_geo,
    rpt_crm_opportunity_pipeline_snapshot.report_region,
    rpt_crm_opportunity_pipeline_snapshot.report_area,
    rpt_crm_opportunity_pipeline_snapshot.report_segment,
    rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name,
    rpt_crm_opportunity_pipeline_snapshot.order_type,
    rpt_crm_opportunity_pipeline_snapshot.order_type_grouped,
    
    --New Logos metrics (based on close date)
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_booked_net_arr = 1
          AND rpt_crm_opportunity_pipeline_snapshot.close_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
          AND rpt_crm_opportunity_pipeline_snapshot.opp_row_num = 1
        THEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count
        ELSE 0
      END
    )                                                          AS qtd_new_logos_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_booked_net_arr = 1
          AND rpt_crm_opportunity_pipeline_snapshot.close_fiscal_quarter_name = date_spine.snapshot_fiscal_quarter_name_fy
          AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_quarter <= date_spine.snapshot_day_of_fiscal_quarter
          AND rpt_crm_opportunity_pipeline_snapshot.opp_row_num = 1
        THEN rpt_crm_opportunity_pipeline_snapshot.net_arr_live
        ELSE 0
      END
    )                                                          AS qtd_new_logos_net_arr,
    
    SUM( 
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_booked_net_arr = 1
          AND rpt_crm_opportunity_pipeline_snapshot.close_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.opp_row_num = 1
        THEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count 
        ELSE 0 
      END
    )                                                          AS ytd_new_logos_count,
    
    SUM(
      CASE 
        WHEN rpt_crm_opportunity_pipeline_snapshot.new_logo_count != 0 
          AND rpt_crm_opportunity_pipeline_snapshot.is_booked_net_arr = 1
          AND rpt_crm_opportunity_pipeline_snapshot.close_fiscal_year = date_spine.snapshot_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.close_day_of_fiscal_year <= date_spine.snapshot_day_of_fiscal_year
          AND rpt_crm_opportunity_pipeline_snapshot.opp_row_num = 1
        THEN rpt_crm_opportunity_pipeline_snapshot.net_arr_live
        ELSE 0
      END
    )                                                          AS ytd_new_logos_net_arr
    
  FROM date_spine
  CROSS JOIN restricted_safe_common_mart_sales.rpt_crm_opportunity_pipeline_snapshot rpt_crm_opportunity_pipeline_snapshot 
  GROUP BY
    date_spine.snapshot_date,
    date_spine.snapshot_fiscal_year,
    date_spine.snapshot_fiscal_quarter,
    date_spine.snapshot_fiscal_quarter_name_fy,
    date_spine.snapshot_day_of_fiscal_quarter,
    date_spine.snapshot_day_of_fiscal_year,
    rpt_crm_opportunity_pipeline_snapshot.report_geo,
    rpt_crm_opportunity_pipeline_snapshot.report_region,
    rpt_crm_opportunity_pipeline_snapshot.report_area,
    rpt_crm_opportunity_pipeline_snapshot.report_segment,
    rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name,
    rpt_crm_opportunity_pipeline_snapshot.order_type,
    rpt_crm_opportunity_pipeline_snapshot.order_type_grouped
),

final AS (
--Combine all metrics
  SELECT
    COALESCE(pipeline_metrics.snapshot_date, new_logos_metrics.snapshot_date)                                     AS snapshot_date,
    COALESCE(pipeline_metrics.snapshot_fiscal_year, new_logos_metrics.snapshot_fiscal_year)                       AS snapshot_fiscal_year,
    COALESCE(pipeline_metrics.snapshot_fiscal_quarter, new_logos_metrics.snapshot_fiscal_quarter)                 AS snapshot_fiscal_quarter,
    COALESCE(pipeline_metrics.snapshot_fiscal_quarter_name_fy, new_logos_metrics.snapshot_fiscal_quarter_name_fy) AS snapshot_fiscal_quarter_name_fy,
    COALESCE(pipeline_metrics.snapshot_day_of_fiscal_quarter, new_logos_metrics.snapshot_day_of_fiscal_quarter)   AS snapshot_day_of_fiscal_quarter,
    COALESCE(pipeline_metrics.snapshot_day_of_fiscal_year, new_logos_metrics.snapshot_day_of_fiscal_year)         AS snapshot_day_of_fiscal_year,
    COALESCE(pipeline_metrics.report_geo, new_logos_metrics.report_geo, 'UNKNOWN')                                AS report_geo,
    COALESCE(pipeline_metrics.report_region, new_logos_metrics.report_region, 'UNKNOWN')                          AS report_region,
    COALESCE(pipeline_metrics.report_area, new_logos_metrics.report_area, 'UNKNOWN')                              AS report_area,
    COALESCE(pipeline_metrics.report_segment, new_logos_metrics.report_segment, 'UNKNOWN')                        AS report_segment,
    COALESCE(pipeline_metrics.sales_qualified_source_name, new_logos_metrics.sales_qualified_source_name, 'UNKNOWN') AS sales_qualified_source_name,
    COALESCE(pipeline_metrics.order_type, new_logos_metrics.order_type, 'UNKNOWN')                                AS order_type,
    COALESCE(pipeline_metrics.order_type_grouped, new_logos_metrics.order_type_grouped, 'UNKNOWN')                AS order_type_grouped,
    
    --Pipeline metrics
    COALESCE(pipeline_metrics.qtd_pipeline_generated_count, 0)                                                    AS qtd_pipeline_generated_count,
    COALESCE(pipeline_metrics.qtd_pipeline_generated_net_arr, 0)                                                  AS qtd_pipeline_generated_net_arr,
    COALESCE(pipeline_metrics.ytd_pipeline_generated_count, 0)      AS ytd_pipeline_generated_count,
    COALESCE(pipeline_metrics.ytd_pipeline_generated_net_arr, 0)    AS ytd_pipeline_generated_net_arr,
    
    --First Order SAO metrics
    COALESCE(pipeline_metrics.qtd_first_order_sao_count, 0)         AS qtd_first_order_sao_count,
    COALESCE(pipeline_metrics.qtd_first_order_sao_pipeline, 0)      AS qtd_first_order_sao_net_arr,
    COALESCE(pipeline_metrics.ytd_first_order_sao_count, 0)         AS ytd_first_order_sao_count,
    COALESCE(pipeline_metrics.ytd_first_order_sao_pipeline, 0)      AS ytd_first_order_sao_pipeline,
    
    --Marketing Generated Pipeline metrics
    COALESCE(pipeline_metrics.qtd_mgp_count, 0)                     AS qtd_mgp_count,
    COALESCE(pipeline_metrics.qtd_mgp_net_arr, 0)                   AS qtd_mgp_net_arr,
    COALESCE(pipeline_metrics.ytd_mgp_count, 0)                     AS ytd_mgp_count,
    COALESCE(pipeline_metrics.ytd_mgp_net_arr, 0)                   AS ytd_mgp_net_arr,
    
    --SDR First Order SAO metrics
    COALESCE(pipeline_metrics.qtd_sdr_first_order_sao_count, 0)     AS qtd_sdr_first_order_sao_count,
    COALESCE(pipeline_metrics.qtd_sdr_first_order_pipeline, 0)      AS qtd_sdr_first_order_pipeline,
    COALESCE(pipeline_metrics.ytd_sdr_first_order_sao_count, 0)     AS ytd_sdr_first_order_sao_count,
    COALESCE(pipeline_metrics.ytd_sdr_first_order_pipeline, 0)      AS ytd_sdr_first_order_sao_net_arr,
    
    --Marketing Generated Pipeline SAO metrics
    COALESCE(pipeline_metrics.qtd_mgp_sao_count, 0)                 AS qtd_mgp_sao_count,
    COALESCE(pipeline_metrics.qtd_mgp_sao_net_arr, 0)               AS qtd_mgp_sao_net_arr,
    COALESCE(pipeline_metrics.ytd_mgp_sao_count, 0)                 AS ytd_mgp_sao_count,
    COALESCE(pipeline_metrics.ytd_mgp_sao_net_arr, 0)               AS ytd_mgp_sao_net_arr,
    
    --New Logos metrics
    COALESCE(new_logos_metrics.qtd_new_logos_count, 0)              AS qtd_new_logos_count,
    COALESCE(new_logos_metrics.qtd_new_logos_net_arr, 0)            AS qtd_new_logos_net_arr,
    COALESCE(new_logos_metrics.ytd_new_logos_count, 0)              AS ytd_new_logos_count,
    COALESCE(new_logos_metrics.ytd_new_logos_net_arr, 0)            AS ytd_new_logos_net_arr
    
  FROM pipeline_metrics
  FULL OUTER JOIN new_logos_metrics
    ON pipeline_metrics.snapshot_date = new_logos_metrics.snapshot_date
    AND pipeline_metrics.report_geo = new_logos_metrics.report_geo
    AND pipeline_metrics.report_region = new_logos_metrics.report_region
    AND pipeline_metrics.report_area = new_logos_metrics.report_area
    AND pipeline_metrics.report_segment = new_logos_metrics.report_segment
    AND pipeline_metrics.sales_qualified_source_name = new_logos_metrics.sales_qualified_source_name
    AND pipeline_metrics.order_type = new_logos_metrics.order_type
    AND pipeline_metrics.order_type_grouped = new_logos_metrics.order_type_grouped

)

SELECT 
  *
FROM 
final
