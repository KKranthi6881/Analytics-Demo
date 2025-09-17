{{ simple_cte([
    ('mart_crm_opportunity_daily_snapshot', 'mart_crm_opportunity_daily_snapshot'),
    ('dim_date', 'dim_date'),
]) }},

open_pipeline_metrics AS (

  SELECT
    snapshot_fiscal_quarter_name,
    snapshot_date,
    snapshot_date.week_of_fiscal_quarter_normalised,
    snapshot_date.current_week_of_fiscal_quarter_normalised,
    CASE 
      WHEN days_in_stage <= 50 THEN '<= 50 days'
      WHEN days_in_stage <= 90 THEN '51-90 days'
      WHEN days_in_stage <= 180 THEN '91-180 days'
      WHEN days_in_stage > 180 THEN '>= 180 days'
    END                                                                                                              AS days_in_stage_bucket,
    CASE
      WHEN days_in_stage > 90 
        AND snapshot_date - sales_last_activity_date > 30
          THEN 'Stale'
      WHEN days_in_stage > 90
          THEN 'Stalled'
      ELSE 'Healthy Pipeline'
    END                                                                                                              AS pipeline_health_bucket,
    report_role_level_1,
    report_role_level_2,
    report_role_level_3,
    report_geo_pubsec_segment,
    forecast_category_name,
    sales_qualified_source_name,

    IFF(DATEDIFF('quarter', snapshot_fiscal_quarter_date, close_fiscal_quarter_date) = 0, 'CQ', 'NQ')                AS quarter_name_cq_or_nq,
    DATEDIFF('quarter', close_date.current_first_day_of_fiscal_quarter, opportunity.snapshot_fiscal_quarter_date)    AS relative_quarter,

    -- The following field facilitates showing the latest week value label considering whether we are at least 3 days into the week.
    MAX(
      CASE
        WHEN snapshot_date.week_of_fiscal_quarter_normalised = snapshot_date.current_week_of_fiscal_quarter_normalised
          THEN snapshot_current_date.day_of_week - 1
      END) >= 3                                                                                                      AS is_current_week_snap_true,
    SUM(net_arr)                                                                                                     AS open_pipeline_net_arr,
    SUM(calculated_deal_count)                                                                                       AS open_deal_count 

  FROM mart_crm_opportunity_daily_snapshot AS opportunity
  LEFT JOIN dim_date AS close_date
    ON opportunity.close_date = close_date.date_actual
  LEFT JOIN dim_date AS snapshot_date
    ON opportunity.snapshot_date = snapshot_date.date_actual
  LEFT JOIN dim_date AS snapshot_current_date
    ON snapshot_date.current_date_actual = snapshot_current_date.date_actual

  WHERE 
    is_eligible_open_pipeline = TRUE
    AND snapshot_fiscal_quarter_date >= DATEADD('quarter', -4, close_date.current_first_day_of_fiscal_quarter)
    AND DATEDIFF('quarter', snapshot_fiscal_quarter_date, close_fiscal_quarter_date) BETWEEN 0 AND 1
    -- per business agreement, filter Wednesday snapshot dates
    AND snapshot_date.day_of_week = 3
  GROUP BY ALL

)

SELECT * 
FROM open_pipeline_metrics