-- current Q = latest full (with EoQ process = after the third business day) quarter
-- e.g. as of 2025-07-31, the current/ latest full Q = FY26-Q1


{{ simple_cte([
    ('dim_date', 'dim_date'),
    ('mart_crm_opportunity_daily_snapshot', 'mart_crm_opportunity_daily_snapshot'),
    ('mart_sales_funnel_target', 'mart_sales_funnel_target')

]) }},

third_business_days_base AS (

  -- Get all third business days with quarter information for both snapshot dates and current quarter logic
  SELECT
    date_day,
    fiscal_year,
    fiscal_quarter,
    fiscal_quarter_name_fy,
    first_day_of_fiscal_quarter,

    -- LAG values for snapshot dates (looking at previous quarter from each 3rd business day)
    LAG(fiscal_year, 1) OVER (ORDER BY date_day)                 AS snapshot_fiscal_year,
    LAG(fiscal_quarter, 1) OVER (ORDER BY date_day)              AS snapshot_fiscal_quarter,
    LAG(fiscal_quarter_name_fy, 1) OVER (ORDER BY date_day)      AS snapshot_fiscal_quarter_name_fy,
    LAG(first_day_of_fiscal_quarter, 1) OVER (ORDER BY date_day) AS snapshot_first_day_of_fiscal_quarter,

    --Check if current date has passed this third business day
    CASE
      WHEN CURRENT_DATE() - 1 >= date_day
        THEN TRUE
      ELSE FALSE
    END AS is_past_third_business_day

  FROM dim_date
  WHERE
    is_third_business_day_of_fiscal_quarter = 1
    AND date_day between dateadd(quarter, -6, current_first_day_of_fiscal_quarter) and CURRENT_DATE() + 90

),

third_business_days AS (

  SELECT
    third_business_days_base.*,

    -- Return the latest fiscal quarter (first day) with completed quarter-end-closing
    LAST_VALUE(
      CASE
        WHEN is_past_third_business_day = TRUE
          THEN snapshot_first_day_of_fiscal_quarter
        ELSE NULL
      END
      IGNORE NULLS
    ) OVER (ORDER BY date_day ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS most_recent_snapshot_first_day_of_fq,
    
    -- Return +1 quarter from the latest full quarter 
    DATEADD(month, 3, most_recent_snapshot_first_day_of_fq) AS first_day_of_nq,

    -- Return one year ago date for LFY calculation
    DATEADD(year, -1, most_recent_snapshot_first_day_of_fq) AS one_year_ago_fiscal_quarter_first_day

  FROM third_business_days_base

),

-- for pipeline generation metrics based on pipe created date
opportunity_pipeline_snapshot_base AS (

  SELECT
    third_business_days.snapshot_fiscal_quarter_name_fy,
    third_business_days.snapshot_first_day_of_fiscal_quarter,
    third_business_days.most_recent_snapshot_first_day_of_fq,
    third_business_days.one_year_ago_fiscal_quarter_first_day,

    mart_crm_opportunity_daily_snapshot.snapshot_date,
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.report_role_level_1             AS role_level_1,
    mart_crm_opportunity_daily_snapshot.report_role_level_2             AS role_level_2,
    mart_crm_opportunity_daily_snapshot.report_role_level_3             AS role_level_3,
    mart_crm_opportunity_daily_snapshot.report_geo_pubsec_segment,
    mart_crm_opportunity_daily_snapshot.order_type_grouped,

    -- sqs name already cleaned up upstream - double check later
    CASE 
      WHEN mart_crm_opportunity_daily_snapshot.opportunity_category = 'Credit' 
        THEN 'Non-SDR Generated'
      WHEN mart_crm_opportunity_daily_snapshot.sales_qualified_source_name = 'SDR Generated' 
        THEN 'SDR Generated'
      ELSE 'Non-SDR Generated'
    END                                                                 AS sales_qualified_source_name,
    mart_crm_opportunity_daily_snapshot.is_net_arr_pipeline_created,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.created_arr,
    mart_crm_opportunity_daily_snapshot.new_logo_count,
    mart_crm_opportunity_daily_snapshot.first_order_saos_generated,
    mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_date,
    mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name

  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN third_business_days
    -- only including snapshot_date = third business day of fiscal quarters
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = third_business_days.date_day
  
  -- filtering for opportunities that were created in the respective quarter 
  WHERE third_business_days.snapshot_fiscal_quarter_name_fy = mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name

),

opportunity_starting_pipeline_snapshot_base AS (

  SELECT
    third_business_days.snapshot_fiscal_quarter_name_fy,
    third_business_days.snapshot_first_day_of_fiscal_quarter,
    third_business_days.most_recent_snapshot_first_day_of_fq,
    third_business_days.one_year_ago_fiscal_quarter_first_day,
    third_business_days.fiscal_quarter_name_fy,

    mart_crm_opportunity_daily_snapshot.snapshot_date,
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.report_role_level_1             AS role_level_1,
    mart_crm_opportunity_daily_snapshot.report_role_level_2             AS role_level_2,
    mart_crm_opportunity_daily_snapshot.report_role_level_3             AS role_level_3,
    mart_crm_opportunity_daily_snapshot.report_geo_pubsec_segment,
    mart_crm_opportunity_daily_snapshot.order_type_grouped,

    -- sqs name already cleaned up upstream - double check later
    CASE 
      WHEN mart_crm_opportunity_daily_snapshot.opportunity_category = 'Credit' 
        THEN 'Non-SDR Generated'
      WHEN mart_crm_opportunity_daily_snapshot.sales_qualified_source_name = 'SDR Generated' 
        THEN 'SDR Generated'
      ELSE 'Non-SDR Generated'
    END                                                                 AS sales_qualified_source_name,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.open_1plus_net_arr,
    mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_name,
    mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_date,
    mart_crm_opportunity_daily_snapshot.is_eligible_open_pipeline,
    mart_crm_opportunity_daily_snapshot.is_jihu_account

  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN third_business_days
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = third_business_days.date_day
  
  WHERE
    -- for starting pipe, we return opportunities closing in the respective quarter on the third business day
    -- instead of looking back at the previous quarter on the third business day in next quarter 
    third_business_days.fiscal_quarter_name_fy = mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_name
    
    AND mart_crm_opportunity_daily_snapshot.is_jihu_account = FALSE
    
),

opportunity_ending_pipeline_snapshot_base_latest_quarter AS (

  SELECT
    third_business_days.snapshot_fiscal_quarter_name_fy,
    third_business_days.snapshot_first_day_of_fiscal_quarter,
    third_business_days.most_recent_snapshot_first_day_of_fq,
    third_business_days.one_year_ago_fiscal_quarter_first_day,
    third_business_days.fiscal_quarter_name_fy,

    mart_crm_opportunity_daily_snapshot.snapshot_date,
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.report_role_level_1             AS role_level_1,
    mart_crm_opportunity_daily_snapshot.report_role_level_2             AS role_level_2,
    mart_crm_opportunity_daily_snapshot.report_role_level_3             AS role_level_3,
    mart_crm_opportunity_daily_snapshot.report_geo_pubsec_segment,
    mart_crm_opportunity_daily_snapshot.order_type_grouped,

    -- sqs name already cleaned up upstream - double check later
    CASE 
      WHEN mart_crm_opportunity_daily_snapshot.opportunity_category = 'Credit' 
        THEN 'Non-SDR Generated'
      WHEN mart_crm_opportunity_daily_snapshot.sales_qualified_source_name = 'SDR Generated' 
        THEN 'SDR Generated'
      ELSE 'Non-SDR Generated'
    END                                                                 AS sales_qualified_source_name,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_name,
    mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_date,
    mart_crm_opportunity_daily_snapshot.is_eligible_open_pipeline,
    mart_crm_opportunity_daily_snapshot.is_jihu_account,
    mart_crm_opportunity_daily_snapshot.is_booked_net_arr,
    mart_crm_opportunity_daily_snapshot.is_won,
    mart_crm_opportunity_daily_snapshot.stage_name

  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN third_business_days
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = third_business_days.date_day

  WHERE 
    -- only include the latest full quarter data
    third_business_days.snapshot_first_day_of_fiscal_quarter = third_business_days.most_recent_snapshot_first_day_of_fq
    
    -- exclude Opps with past close date
    AND mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_date >= third_business_days.snapshot_first_day_of_fiscal_quarter

),

opportunity_ending_pipeline_snapshot_joined_latest_quarter AS (

  SELECT
    starting.dim_crm_opportunity_id,
    starting.close_fiscal_quarter_name,
    ending.close_fiscal_quarter_name                                     AS ending_close_fiscal_quarter_name,

    starting.role_level_1,
    starting.role_level_2,
    starting.role_level_3,
    starting.report_geo_pubsec_segment,
    starting.sales_qualified_source_name,
    starting.order_type_grouped,
    starting.open_1plus_net_arr                                          AS starting_pipe,
    IFF(ending.is_booked_net_arr = TRUE, ending.net_arr, NULL)           AS booked_pipe,
    IFF(
      ending.close_fiscal_quarter_date > starting.close_fiscal_quarter_date
      AND (ending.is_eligible_open_pipeline = TRUE 
          OR ending.is_won = TRUE 
          OR ending.stage_name = '8-Closed Lost'),
      ending.net_arr,
      NULL
    )                                                                    AS pushed_pipe

  FROM opportunity_starting_pipeline_snapshot_base                       AS starting
  LEFT JOIN opportunity_ending_pipeline_snapshot_base_latest_quarter     AS ending
    ON starting.dim_crm_opportunity_id = ending.dim_crm_opportunity_id
  WHERE 
    starting.close_fiscal_quarter_date = starting.most_recent_snapshot_first_day_of_fq

),

opportunity_ending_pipeline_snapshot_base_lfy AS (

  SELECT
    third_business_days.snapshot_fiscal_quarter_name_fy,
    third_business_days.snapshot_first_day_of_fiscal_quarter,
    third_business_days.most_recent_snapshot_first_day_of_fq,
    third_business_days.one_year_ago_fiscal_quarter_first_day,
    third_business_days.fiscal_quarter_name_fy,

    mart_crm_opportunity_daily_snapshot.snapshot_date,
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.report_role_level_1             AS role_level_1,
    mart_crm_opportunity_daily_snapshot.report_role_level_2             AS role_level_2,
    mart_crm_opportunity_daily_snapshot.report_role_level_3             AS role_level_3,
    mart_crm_opportunity_daily_snapshot.report_geo_pubsec_segment,
    mart_crm_opportunity_daily_snapshot.order_type_grouped,

    -- sqs name already cleaned up upstream - double check later
    CASE 
      WHEN mart_crm_opportunity_daily_snapshot.opportunity_category = 'Credit' 
        THEN 'Non-SDR Generated'
      WHEN mart_crm_opportunity_daily_snapshot.sales_qualified_source_name = 'SDR Generated' 
        THEN 'SDR Generated'
      ELSE 'Non-SDR Generated'
    END                                                                 AS sales_qualified_source_name,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_name,
    mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_date,
    mart_crm_opportunity_daily_snapshot.is_eligible_open_pipeline,
    mart_crm_opportunity_daily_snapshot.is_jihu_account,
    mart_crm_opportunity_daily_snapshot.is_booked_net_arr,
    mart_crm_opportunity_daily_snapshot.is_won,
    mart_crm_opportunity_daily_snapshot.stage_name

  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN third_business_days
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = third_business_days.date_day

  WHERE 
    -- only include past year data
    third_business_days.snapshot_first_day_of_fiscal_quarter = third_business_days.one_year_ago_fiscal_quarter_first_day
    
    -- exclude Opps with past close date
    AND mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_date >= third_business_days.snapshot_first_day_of_fiscal_quarter

),

opportunity_ending_pipeline_snapshot_joined_lfy AS (

  SELECT
    starting.dim_crm_opportunity_id,
    starting.close_fiscal_quarter_name,
    ending.close_fiscal_quarter_name                            AS ending_close_fiscal_quarter_name,

    starting.role_level_1,
    starting.role_level_2,
    starting.role_level_3,
    starting.report_geo_pubsec_segment,
    starting.sales_qualified_source_name,
    starting.order_type_grouped,
    starting.open_1plus_net_arr                                 AS starting_pipe,
    IFF(ending.is_booked_net_arr = TRUE, ending.net_arr, NULL)  AS booked_pipe,
    IFF(
      ending.close_fiscal_quarter_date > starting.close_fiscal_quarter_date
      AND (ending.is_eligible_open_pipeline = TRUE 
          OR ending.is_won = TRUE 
          OR ending.stage_name = '8-Closed Lost'),
      ending.net_arr,
      NULL
    )                                                           AS pushed_pipe

  FROM opportunity_starting_pipeline_snapshot_base              AS starting
  LEFT JOIN opportunity_ending_pipeline_snapshot_base_lfy       AS ending
    ON starting.dim_crm_opportunity_id = ending.dim_crm_opportunity_id
  WHERE 
    starting.close_fiscal_quarter_date = starting.one_year_ago_fiscal_quarter_first_day

),

targets_base AS (

  SELECT
    mart_sales_funnel_target.target_month,
    dim_date.fiscal_quarter_name_fy,
    dim_date.first_day_of_fiscal_quarter,
    IFF(dim_date.first_day_of_fiscal_quarter = third_business_days.most_recent_snapshot_first_day_of_fq,
        'CQ',
        'NQ'
    )                                                                     AS time_period,
    mart_sales_funnel_target.kpi_name,
    CASE
      WHEN mart_sales_funnel_target.kpi_name = 'Net ARR' THEN 'Net ARR'
      WHEN mart_sales_funnel_target.kpi_name = 'Net ARR Pipeline Created' THEN 'Total Pipeline Generation'
      WHEN mart_sales_funnel_target.kpi_name = 'Stage 1 Opportunities' THEN 'First Order SAO Gen (#)'
    END                                                                   AS metric,

    mart_sales_funnel_target.crm_user_role_level_1                        AS role_level_1,
    mart_sales_funnel_target.crm_user_role_level_2                        AS role_level_2,
    mart_sales_funnel_target.crm_user_role_level_3                        AS role_level_3,
    IFF(
      mart_sales_funnel_target.crm_user_role_level_2 = 'AMER_PUBSEC',
      'AMER-PUBSEC',
      mart_sales_funnel_target.crm_user_role_level_1
    )                                                                     AS report_geo_pubsec_segment,
    mart_sales_funnel_target.order_type_grouped,
    IFF(
      sales_qualified_source_name = 'Missing sales_qualified_source_name',
      'Non-SDR Generated',
      sales_qualified_source_name
    )                                                                     AS sales_qualified_source_name,
    IFF(
      dim_date.first_day_of_fiscal_quarter != third_business_days.most_recent_snapshot_first_day_of_fq
        AND kpi_name != 'Net ARR',
      NULL,
      allocated_target
    )                                                                     AS metric_sum_all,
    IFF(
      mart_sales_funnel_target.kpi_name = 'Net ARR Pipeline Created'
      AND mart_sales_funnel_target.order_type_grouped = '2) Growth (Growth / New - Connected / Churn / Contraction)'
      AND dim_date.first_day_of_fiscal_quarter = third_business_days.most_recent_snapshot_first_day_of_fq,
      allocated_target,
      NULL
    )                                                                     AS metric_sum_growth_pipe_gen

  FROM mart_sales_funnel_target
  INNER JOIN dim_date
    ON mart_sales_funnel_target.target_month = dim_date.date_actual 
  INNER JOIN third_business_days
    ON (dim_date.first_day_of_fiscal_quarter = third_business_days.most_recent_snapshot_first_day_of_fq
      OR dim_date.first_day_of_fiscal_quarter = third_business_days.first_day_of_nq)
  WHERE 
    mart_sales_funnel_target.kpi_name IN ('Net ARR', 'Net ARR Pipeline Created', 'Stage 1 Opportunities')
    -- selecting one row from the date spine (third_business_days) CTE to prevent duplicates   
    AND third_business_days.first_day_of_fiscal_quarter = third_business_days.most_recent_snapshot_first_day_of_fq

),

placeholder_cte_structure AS (

  SELECT DISTINCT
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name
  FROM opportunity_starting_pipeline_snapshot_base

),

------------ used in final union
total_pipe_gen_current AS (

  SELECT
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'Total Pipeline Generation'                          AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(created_arr)                                     AS metric_sum
  FROM opportunity_pipeline_snapshot_base
  
  -- for CQ, we filter for the latest full fiscal quarter (passed third business day)
  WHERE snapshot_first_day_of_fiscal_quarter = most_recent_snapshot_first_day_of_fq
  GROUP BY ALL

),

growth_pipe_gen_current AS (

  SELECT
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'Growth Pipeline Generation ($)'                     AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(created_arr)                                     AS metric_sum
  FROM opportunity_pipeline_snapshot_base
  WHERE 
    snapshot_first_day_of_fiscal_quarter = most_recent_snapshot_first_day_of_fq
    AND order_type_grouped = '2) Growth (Growth / New - Connected / Churn / Contraction)'
  GROUP BY ALL

),

first_order_saos_current AS (

  SELECT
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'First Order SAO Gen (#)'                            AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(first_order_saos_generated)                      AS metric_sum
  FROM opportunity_pipeline_snapshot_base
  WHERE snapshot_first_day_of_fiscal_quarter = most_recent_snapshot_first_day_of_fq
  GROUP BY ALL

),

total_pipe_gen_lfy AS (

  SELECT
    'PY Actuals (QTD)'                                   AS column_name,
    'CQ'                                                 AS time_period,
    'Total Pipeline Generation'                          AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(created_arr)                                     AS metric_sum
  FROM opportunity_pipeline_snapshot_base
  
  -- for past year, we look at the -1 year from the latest full fiscal quarter (passed third business day)
  WHERE snapshot_first_day_of_fiscal_quarter = one_year_ago_fiscal_quarter_first_day
  GROUP BY ALL

),

growth_pipe_gen_lfy AS (

  SELECT 
    'PY Actuals (QTD)'                                   AS column_name,
    'CQ'                                                 AS time_period,
    'Growth Pipeline Generation ($)'                     AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(created_arr)                                     AS metric_sum
  FROM opportunity_pipeline_snapshot_base
  WHERE 
    snapshot_first_day_of_fiscal_quarter = one_year_ago_fiscal_quarter_first_day
    AND order_type_grouped = '2) Growth (Growth / New - Connected / Churn / Contraction)'
  GROUP BY ALL

),

first_order_saos_lfy AS (

  SELECT
    'PY Actuals (QTD)'                                   AS column_name,
    'CQ'                                                 AS time_period,
    'First Order SAO Gen (#)'                            AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(first_order_saos_generated)                      AS metric_sum
  FROM opportunity_pipeline_snapshot_base
  WHERE 
    snapshot_first_day_of_fiscal_quarter = one_year_ago_fiscal_quarter_first_day
  GROUP BY ALL

),

starting_pipeline_current_q_summarized AS (

  SELECT
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'Starting Pipeline ($)'                              AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(open_1plus_net_arr)                             AS metric_sum
  FROM opportunity_starting_pipeline_snapshot_base
  WHERE 
    close_fiscal_quarter_date = most_recent_snapshot_first_day_of_fq
  GROUP BY ALL

),

ending_pushed_pipe_current_q_summarized_booked AS (

  SELECT
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'Booked Pipeline ($)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(booked_pipe)                                     AS metric_sum
  FROM opportunity_ending_pipeline_snapshot_joined_latest_quarter
  GROUP BY ALL

),

ending_pushed_pipe_current_q_summarized_pushed AS (

  SELECT
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'Pushed Pipeline ($)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(pushed_pipe)                                     AS metric_sum
  FROM opportunity_ending_pipeline_snapshot_joined_latest_quarter
  GROUP BY ALL

),

starting_pipeline_lfy_summarized AS (

  SELECT
    'PY Actuals (QTD)'                                   AS column_name,
    'CQ'                                                 AS time_period,
    'Starting Pipeline ($)'                              AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(open_1plus_net_arr)                             AS metric_sum
  FROM opportunity_starting_pipeline_snapshot_base
  WHERE 
    close_fiscal_quarter_date = one_year_ago_fiscal_quarter_first_day
  GROUP BY ALL

),

ending_pushed_pipe_lfy_summarized_booked AS (

  SELECT
    'PY Actuals (QTD)'                                   AS column_name,
    'CQ'                                                 AS time_period,
    'Booked Pipeline ($)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(booked_pipe)                                     AS metric_sum
  FROM opportunity_ending_pipeline_snapshot_joined_lfy
  GROUP BY ALL

),

ending_pushed_pipe_lfy_summarized_pushed AS (

  SELECT
    'PY Actuals (QTD)'                                   AS column_name,
    'CQ'                                                 AS time_period,
    'Pushed Pipeline ($)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(pushed_pipe)                                     AS metric_sum
  FROM opportunity_ending_pipeline_snapshot_joined_lfy
  GROUP BY ALL

),

targets_table_targets_minus_growth AS (

  SELECT
    'Target'                                             AS column_name,
    time_period,
    metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(metric_sum_all)                                  AS metric_sum
  FROM targets_base
  GROUP BY ALL

),

growth_pipe_gen_target AS (

  SELECT
    'Target'                                             AS column_name,
    time_period,
    'Growth Pipeline Generation ($)'                     AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    SUM(metric_sum_growth_pipe_gen)                      AS metric_sum
  FROM targets_base
  GROUP BY ALL

),

-- placeholder CTEs for the table format in Tableau

pushed_pipe_cq AS (

  SELECT 
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'Pushed Pipeline (%)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    NULL                                                 AS metric_sum
  FROM placeholder_cte_structure

),

booked_pipe_cq AS (

  SELECT 
    'Actuals'                                            AS column_name,
    'CQ'                                                 AS time_period,
    'Booked Pipeline (%)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    NULL                                                 AS metric_sum
  FROM placeholder_cte_structure

),

pushed_pipe_nq AS (

  SELECT 
    'Actuals'                                            AS column_name,
    'NQ'                                                 AS time_period,
    'Pushed Pipeline (%)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    NULL                                                 AS metric_sum
  FROM placeholder_cte_structure

),

booked_pipe_nq AS (

  SELECT 
    'Actuals'                                            AS column_name,
    'NQ'                                                 AS time_period,
    'Booked Pipeline (%)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    NULL                                                 AS metric_sum
  FROM placeholder_cte_structure

),

booked_target AS (

  SELECT 
    'Target'                                             AS column_name,
    'CQ'                                                 AS time_period,
    'Booked Pipeline (%)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    0.2                                                  AS metric_sum
  FROM placeholder_cte_structure

),

pushed_target AS (

  SELECT 
    'Target'                                             AS column_name,
    'CQ'                                                 AS time_period,
    'Pushed Pipeline (%)'                                AS metric,
    role_level_1,
    role_level_2,
    role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    0.35                                                 AS metric_sum
  FROM placeholder_cte_structure

),

final AS (

  SELECT * FROM total_pipe_gen_current
  UNION ALL
  SELECT * FROM growth_pipe_gen_current
  UNION ALL
  SELECT * FROM first_order_saos_current
  UNION ALL
  SELECT * FROM total_pipe_gen_lfy
  UNION ALL
  SELECT * FROM growth_pipe_gen_lfy
  UNION ALL
  SELECT * FROM first_order_saos_lfy

  UNION ALL
  SELECT * FROM starting_pipeline_current_q_summarized
  UNION ALL
  SELECT * FROM ending_pushed_pipe_current_q_summarized_booked
  UNION ALL
  SELECT * FROM ending_pushed_pipe_current_q_summarized_pushed
  UNION ALL
  SELECT * FROM starting_pipeline_lfy_summarized
  UNION ALL
  SELECT * FROM ending_pushed_pipe_lfy_summarized_booked
  UNION ALL
  SELECT * FROM ending_pushed_pipe_lfy_summarized_pushed

  UNION ALL
  SELECT * FROM targets_table_targets_minus_growth
  UNION ALL
  SELECT * FROM growth_pipe_gen_target

  UNION ALL
  SELECT * FROM pushed_pipe_cq
  UNION ALL
  SELECT * FROM booked_pipe_cq
  UNION ALL
  SELECT * FROM pushed_pipe_nq
  UNION ALL
  SELECT * FROM booked_pipe_nq
  UNION ALL
  SELECT * FROM booked_target
  UNION ALL
  SELECT * FROM pushed_target

)

SELECT * FROM final

