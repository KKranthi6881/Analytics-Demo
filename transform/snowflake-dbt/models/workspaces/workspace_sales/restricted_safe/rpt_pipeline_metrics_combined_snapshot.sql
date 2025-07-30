{{ simple_cte([
    ('dim_date', 'dim_date'),
    ('mart_crm_opportunity_daily_snapshot', 'mart_crm_opportunity_daily_snapshot'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('mart_sales_funnel_target', 'mart_sales_funnel_target')

]) }},

one_year_ago_quarter_lookup AS (

  SELECT 
    fiscal_quarter_name_fy AS one_year_ago_fq,
    first_day_of_fiscal_quarter AS one_year_ago_fq_first_day
  FROM dim_date
  WHERE fiscal_quarters_ago = 5
  LIMIT 1

),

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

    -- Get the previous quarter name for live data logic
    --LAG(fiscal_quarter_name_fy, 1) OVER (ORDER BY first_day_of_fiscal_quarter) AS previous_fiscal_quarter_name_fy
  FROM dim_date
  WHERE
    is_third_business_day_of_fiscal_quarter = 1
    AND date_day between dateadd(quarter, -6, current_first_day_of_fiscal_quarter) and CURRENT_DATE() + 90

),

third_business_days AS (

  SELECT
    third_business_days_base.*,

    -- Returning the latest fiscal quarter with completed quarter-end-closing
    LAST_VALUE(
      CASE
        WHEN is_past_third_business_day = TRUE
          THEN snapshot_first_day_of_fiscal_quarter
        ELSE NULL
      END
      IGNORE NULLS
    ) OVER (ORDER BY date_day ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS most_recent_snapshot_first_day_of_fq,
    --
    DATEADD(month, 3, most_recent_snapshot_first_day_of_fq) AS first_day_of_nq,

    --Get the fiscal quarter name from 4 quarters ago (1 year back) using CTE
    one_year_ago_quarter_lookup.one_year_ago_fq,
    one_year_ago_quarter_lookup.one_year_ago_fq_first_day
  FROM third_business_days_base
  CROSS JOIN one_year_ago_quarter_lookup

),

-- for pipeline generation metrics based on pipe created date
opportunity_pipeline_snapshot_base AS (

  SELECT
    third_business_days.snapshot_fiscal_quarter_name_fy,
    third_business_days.snapshot_first_day_of_fiscal_quarter,
    third_business_days.most_recent_snapshot_first_day_of_fq,
    third_business_days.one_year_ago_fq_first_day,
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.report_role_level_1             AS role_level_1,
    mart_crm_opportunity_daily_snapshot.report_role_level_2             AS role_level_2,
    mart_crm_opportunity_daily_snapshot.report_role_level_3             AS role_level_3,
    mart_crm_opportunity_daily_snapshot.report_geo_pubsec_segment,
    mart_crm_opportunity_daily_snapshot.order_type_grouped,
    -- mart_crm_opportunity_daily_snapshot.opportunity_category,
    -- mart_crm_opportunity_daily_snapshot.sales_qualified_source_name,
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
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = third_business_days.date_day
  WHERE third_business_days.snapshot_fiscal_quarter_name_fy = mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name

),

-- for starting pipeline metrics based on close date
opportunity_bookings_snapshot_base AS (

  SELECT
    third_business_days.snapshot_fiscal_quarter_name_fy,
    third_business_days.snapshot_first_day_of_fiscal_quarter,
    third_business_days.most_recent_snapshot_first_day_of_fq,
    third_business_days.one_year_ago_fq_first_day,
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.report_role_level_1,
    mart_crm_opportunity_daily_snapshot.report_role_level_2,
    mart_crm_opportunity_daily_snapshot.report_role_level_3,
    mart_crm_opportunity_daily_snapshot.report_geo_pubsec_segment,
    mart_crm_opportunity_daily_snapshot.order_type_grouped,
    --mart_crm_opportunity_daily_snapshot.opportunity_category,
    --mart_crm_opportunity_daily_snapshot.sales_qualified_source_name,
    CASE 
      WHEN mart_crm_opportunity_daily_snapshot.opportunity_category = 'Credit' 
        THEN 'Non-SDR Generated'
      WHEN mart_crm_opportunity_daily_snapshot.sales_qualified_source_name = 'SDR Generated' 
        THEN 'SDR Generated'
      ELSE 'Non-SDR Generated'
    END                                                                 AS sales_qualified_source_name,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_date,
    mart_crm_opportunity_daily_snapshot.is_eligible_open_pipeline,
    mart_crm_opportunity_daily_snapshot.is_jihu_account


  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN third_business_days
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = third_business_days.date_day
  WHERE third_business_days.snapshot_fiscal_quarter_name_fy = mart_crm_opportunity_daily_snapshot.close_fiscal_quarter_name

),

-- target_base AS (

--   SELECT
--   FROM mart_sales_funnel_target
--   INNER JOIN dim_date
--     ON mart_sales_funnel_target.target_month = dim_date.date_actual
--   INNER JOIN third_business_days
--     ON (dim_date.first_day_of_fiscal_quarter = third_business_days.most_recent_snapshot_first_day_of_fq
--       OR dim_date.first_day_of_fiscal_quarter = third_business_days.first_day_of_nq)
--   WHERE 
  





-- ),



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
  WHERE snapshot_first_day_of_fiscal_quarter = one_year_ago_fq_first_day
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
    snapshot_first_day_of_fiscal_quarter = one_year_ago_fq_first_day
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
    snapshot_first_day_of_fiscal_quarter = one_year_ago_fq_first_day
  GROUP BY ALL

)




















SELECT * FROM opportunity_pipeline_snapshot_base