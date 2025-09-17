{{ simple_cte([
    ('dim_date', 'dim_date'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('rpt_forecast_bookings_bucketing', 'rpt_forecast_bookings_bucketing')
]) }},

weekly_totals AS (

  SELECT
    opp.report_role_level_1,
    opp.report_role_level_2,
    opp.report_role_level_3,
    dim_date.week_of_fiscal_quarter_normalised,
    dim_date.current_week_of_fiscal_quarter_normalised,
    opp.close_fiscal_quarter_name,
    bucketing.bucket,
    DATEDIFF('quarter', dim_date.current_first_day_of_fiscal_quarter, opp.close_fiscal_quarter_date) AS relative_quarter,
    SUM(bookings) AS total_created_closed

  FROM rpt_forecast_bookings_bucketing AS bucketing
  LEFT JOIN mart_crm_opportunity       AS opp
      ON bucketing.dim_crm_opportunity_id = opp.dim_crm_opportunity_id
  LEFT JOIN dim_date
      ON opp.close_date = dim_date.date_actual
  WHERE opp.arr_created_fiscal_quarter_date = opp.close_fiscal_quarter_date
      AND opp.created_fiscal_quarter_date = opp.close_fiscal_quarter_date
      AND opp.fpa_master_bookings_flag = TRUE
      AND
      (
        opp.close_fiscal_quarter_date <= dim_date.current_first_day_of_fiscal_quarter
        AND
        opp.close_fiscal_quarter_date >= DATEADD('quarter', -5, dim_date.current_first_day_of_fiscal_quarter)
      )
      AND COALESCE(opp.reason_for_loss, 'null') != 'Merged into another opportunity'
      AND (opp.order_type LIKE '%1%' OR opp.order_type LIKE '%2%' OR opp.order_type LIKE '%3%')
      AND opp.opportunity_category NOT LIKE '%Decom%'
      AND opp.opportunity_category != 'Internal Correction'
      AND opp.report_role_level_1 IN ('AMER', 'EMEA', 'PUBSEC', 'SMB', 'APJ')
      AND opp.close_date <= dim_date.current_date_actual
      AND bucket IN ('Created and Closed', 'Pulled Forward')
  {{ dbt_utils.group_by(n=8) }}

),

-- Get all unique dimensions
dimensions AS (

  SELECT DISTINCT
    report_role_level_1,
    report_role_level_2,
    report_role_level_3,
    close_fiscal_quarter_name,
    current_week_of_fiscal_quarter_normalised,
    bucket,
    relative_quarter
  FROM weekly_totals

),
-- Get all weeks that appear in the data
weeks AS (

  SELECT DISTINCT week_of_fiscal_quarter_normalised
  FROM weekly_totals
  WHERE week_of_fiscal_quarter_normalised IS NOT NULL

),

-- Create a complete grid of all dimensions x all weeks
dimension_week_grid AS (

  SELECT 
    dimensions.report_role_level_1,
    dimensions.report_role_level_2,
    dimensions.report_role_level_3,
    dimensions.close_fiscal_quarter_name,
    dimensions.current_week_of_fiscal_quarter_normalised,
    dimensions.bucket,
    dimensions.relative_quarter,
    weeks.week_of_fiscal_quarter_normalised
  FROM dimensions
  CROSS JOIN weeks
),

-- Join back to get the actual data, filling missing weeks with 0
complete_data AS (

  SELECT 
    dimension_week_grid.report_role_level_1,
    dimension_week_grid.report_role_level_2,
    dimension_week_grid.report_role_level_3,
    dimension_week_grid.week_of_fiscal_quarter_normalised,
    dimension_week_grid.current_week_of_fiscal_quarter_normalised,
    dimension_week_grid.close_fiscal_quarter_name,
    dimension_week_grid.bucket,
    dimension_week_grid.relative_quarter,
    COALESCE(weekly_totals.total_created_closed, 0) AS total_created_closed
  FROM dimension_week_grid
  LEFT JOIN weekly_totals
    ON dimension_week_grid.report_role_level_1 = weekly_totals.report_role_level_1
    AND dimension_week_grid.report_role_level_2 = weekly_totals.report_role_level_2
    AND dimension_week_grid.report_role_level_3 = weekly_totals.report_role_level_3
    AND dimension_week_grid.close_fiscal_quarter_name = weekly_totals.close_fiscal_quarter_name
    AND dimension_week_grid.current_week_of_fiscal_quarter_normalised = weekly_totals.current_week_of_fiscal_quarter_normalised
    AND dimension_week_grid.bucket = weekly_totals.bucket
    AND dimension_week_grid.relative_quarter = weekly_totals.relative_quarter
    AND dimension_week_grid.week_of_fiscal_quarter_normalised = weekly_totals.week_of_fiscal_quarter_normalised

), final AS (

  SELECT 
    report_role_level_1,
    report_role_level_2,
    report_role_level_3,
    week_of_fiscal_quarter_normalised,
    current_week_of_fiscal_quarter_normalised,
    close_fiscal_quarter_name,
    bucket,
    relative_quarter,
    total_created_closed,
    SUM(total_created_closed) OVER (
      PARTITION BY 
        report_role_level_1,
        report_role_level_2,
        report_role_level_3,
        close_fiscal_quarter_name,
        current_week_of_fiscal_quarter_normalised,
        bucket,
        relative_quarter
      ORDER BY week_of_fiscal_quarter_normalised
      ROWS UNBOUNDED PRECEDING
    ) AS running_total_created_closed
  FROM complete_data
)

SELECT *
FROM final
ORDER BY 
  report_role_level_1,
  report_role_level_2,
  report_role_level_3,
  close_fiscal_quarter_name,
  current_week_of_fiscal_quarter_normalised,
  bucket,
  relative_quarter,
  week_of_fiscal_quarter_normalised