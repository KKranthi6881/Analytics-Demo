{{ simple_cte([
    ('dim_date', 'dim_date'),
    ('dim_crm_user', 'dim_crm_user'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy'),
    ('mart_sales_funnel_target', 'mart_sales_funnel_target'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('rpt_sales_clari_net_arr_forecast', 'rpt_sales_clari_net_arr_forecast')
]) }},

/*
VP level (role level 1) and AVP level (role level 2) data are calculated separately instead of using both role level 1 and role level 2 columns in each CTE,
because for the forecast and targets models, the sum of AVP data doesn't add up to VP level data.

Therefore, we calculate VP level and AVP level separately and union them in the final CTE.

The following forecast, target, and booking metrics are included in this model:
- Churn and contraction
- Gross ARR
- Growth
- Net ARR
- New logo
- Professional services
*/

scaffold_vp AS (

  SELECT DISTINCT
    crm_user_role_level_1        AS report_role_value,
    crm_user_geo_pubsec_segment  AS report_geo_pubsec_segment
  FROM dim_crm_user_hierarchy
  WHERE crm_user_role_level_1 NOT IN ('ALL', 'PUBSEC', 'BDR')

),

scaffold_avp AS (

  SELECT DISTINCT
    crm_user_role_level_2        AS report_role_value,
    crm_user_geo_pubsec_segment  AS report_geo_pubsec_segment
  FROM dim_crm_user_hierarchy
  WHERE
    crm_user_role_level_2 IS NOT NULL
    AND crm_user_role_level_2 NOT LIKE 'SMB_%'
    AND crm_user_role_level_2 NOT IN ('AMER', 'EMEA', 'APJ', 'PUBSEC', 'EMEA_RUS')
    AND crm_user_geo_pubsec_segment != 'ALL'

),

--------------------------------------- base CTEs for further aggregation
-- forecasts
current_quarter_forecasts_base_vp AS (

  SELECT
    dim_crm_user.user_role_level_1  AS report_role_value,
    field_name,
    forecast_value                  AS cq_forecast_value
  FROM rpt_sales_clari_net_arr_forecast
  JOIN dim_date
    ON rpt_sales_clari_net_arr_forecast.week_start_date = dim_date.date_actual
  LEFT JOIN dim_crm_user
    ON rpt_sales_clari_net_arr_forecast.crm_user_id = dim_crm_user.dim_crm_user_id
  WHERE
    rpt_sales_clari_net_arr_forecast.week_start_date <= dim_date.current_date_actual
    AND rpt_sales_clari_net_arr_forecast.week_end_date >= dim_date.current_date_actual
    AND sales_team_role LIKE 'VP%'
    AND dim_crm_user.user_role_level_1 = COALESCE(dim_crm_user.user_role_level_3, dim_crm_user.user_role_level_2, dim_crm_user.user_role_level_1)
    AND field_name IN ('Forecasted Churn', 'Gross Most Likely', 'Net Most Likely', 'New Logo Forecast', 'Professional Services Most Likely')
    AND dim_date.first_day_of_fiscal_quarter = dim_date.current_first_day_of_fiscal_quarter

),

current_quarter_forecasts_base_avp AS (

  SELECT
    dim_crm_user.user_role_level_2  AS report_role_value,
    field_name,
    forecast_value                  AS cq_forecast_value
  FROM rpt_sales_clari_net_arr_forecast
  JOIN dim_date
    ON rpt_sales_clari_net_arr_forecast.week_start_date = dim_date.date_actual
  LEFT JOIN dim_crm_user
    ON rpt_sales_clari_net_arr_forecast.crm_user_id = dim_crm_user.dim_crm_user_id
  WHERE
    rpt_sales_clari_net_arr_forecast.week_start_date <= dim_date.current_date_actual
    AND rpt_sales_clari_net_arr_forecast.week_end_date >= dim_date.current_date_actual
    AND (sales_team_role LIKE 'AVP%' OR sales_team_role LIKE '%RD%')
    AND dim_crm_user.user_role_level_2 = COALESCE(dim_crm_user.user_role_level_3, dim_crm_user.user_role_level_2, dim_crm_user.user_role_level_1)
    AND field_name IN ('Forecasted Churn', 'Gross Most Likely', 'Net Most Likely', 'New Logo Forecast', 'Professional Services Most Likely')
    AND dim_date.first_day_of_fiscal_quarter = dim_date.current_first_day_of_fiscal_quarter

),

next_quarter_forecasts_base_vp AS (

  SELECT
    dim_crm_user.user_role_level_1  AS report_role_value,
    field_name,
    forecast_value                  AS nq_forecast_value
  FROM rpt_sales_clari_net_arr_forecast
  JOIN dim_date
    ON rpt_sales_clari_net_arr_forecast.week_start_date = DATEADD('quarter', 1, dim_date.date_actual)
  LEFT JOIN dim_crm_user
    ON rpt_sales_clari_net_arr_forecast.crm_user_id = dim_crm_user.dim_crm_user_id
  WHERE
    sales_team_role LIKE 'VP%'
    AND dim_crm_user.user_role_level_1 = COALESCE(dim_crm_user.user_role_level_3, dim_crm_user.user_role_level_2, dim_crm_user.user_role_level_1)
    AND field_name IN ('Forecasted Churn', 'Gross Most Likely', 'Net Most Likely', 'New Logo Forecast', 'Professional Services Most Likely')
    AND dim_date.first_day_of_fiscal_quarter = dim_date.current_first_day_of_fiscal_quarter

),

next_quarter_forecasts_base_avp AS (

  SELECT
    dim_crm_user.user_role_level_2  AS report_role_value,
    field_name,
    forecast_value                  AS nq_forecast_value
  FROM rpt_sales_clari_net_arr_forecast
  JOIN dim_date
    ON rpt_sales_clari_net_arr_forecast.week_start_date = DATEADD('quarter', 1, dim_date.date_actual)
  LEFT JOIN dim_crm_user
    ON rpt_sales_clari_net_arr_forecast.crm_user_id = dim_crm_user.dim_crm_user_id
  WHERE
    (sales_team_role LIKE 'AVP%' OR sales_team_role LIKE '%RD%')
    AND dim_crm_user.user_role_level_2 = COALESCE(dim_crm_user.user_role_level_3, dim_crm_user.user_role_level_2, dim_crm_user.user_role_level_1)
    AND field_name IN ('Forecasted Churn', 'Gross Most Likely', 'Net Most Likely', 'New Logo Forecast', 'Professional Services Most Likely')
    AND dim_date.first_day_of_fiscal_quarter = dim_date.current_first_day_of_fiscal_quarter

),

-- targets
current_quarter_targets_base_vp AS (

  SELECT
    crm_user_role_level_1  AS report_role_value,
    kpi_name,
    order_type_name,
    SUM(allocated_target)  AS cq_target_value

  FROM mart_sales_funnel_target
  JOIN dim_date
    ON mart_sales_funnel_target.target_month = dim_date.date_actual
  WHERE
      dim_date.fiscal_year = dim_date.current_fiscal_year
      AND dim_date.fiscal_quarter_name_fy = dim_date.current_fiscal_quarter_name_fy
      AND kpi_name IN ('Net ARR', 'Churn', 'Contraction', 'New Logos', 'PS Value', 'Clari Net ARR AVP')
  GROUP BY 1,2,3

),

current_quarter_targets_base_avp AS (

  SELECT
    crm_user_role_level_2  AS report_role_value,
    kpi_name,
    order_type_name,
    SUM(allocated_target)  AS cq_target_value

  FROM mart_sales_funnel_target
  JOIN dim_date
    ON mart_sales_funnel_target.target_month = dim_date.date_actual
  WHERE
      dim_date.fiscal_year = dim_date.current_fiscal_year
      AND dim_date.fiscal_quarter_name_fy = dim_date.current_fiscal_quarter_name_fy
      AND kpi_name IN ('Net ARR', 'Churn', 'Contraction', 'New Logos', 'PS Value', 'Clari Net ARR AVP')
  GROUP BY 1,2,3

),

next_quarter_targets_base_vp AS (

  SELECT
    crm_user_role_level_1  AS report_role_value,
    kpi_name,
    order_type_name,
    SUM(allocated_target)  AS nq_target_value
  FROM mart_sales_funnel_target
  JOIN dim_date
    ON mart_sales_funnel_target.target_month = dim_date.date_actual
  WHERE
    dim_date.first_day_of_fiscal_quarter = DATEADD('quarter', 1, dim_date.current_first_day_of_fiscal_quarter)
    AND kpi_name IN ('Net ARR', 'Churn', 'Contraction', 'New Logos', 'PS Value')
  GROUP BY 1,2,3

),

next_quarter_targets_base_avp AS (

  SELECT
    crm_user_role_level_2  AS report_role_value,
    kpi_name,
    order_type_name,
    SUM(allocated_target)  AS nq_target_value
  FROM mart_sales_funnel_target
  JOIN dim_date
    ON mart_sales_funnel_target.target_month = dim_date.date_actual
  WHERE
    dim_date.first_day_of_fiscal_quarter = DATEADD('quarter', 1, dim_date.current_first_day_of_fiscal_quarter)
    AND kpi_name IN ('Net ARR', 'Churn', 'Contraction', 'New Logos', 'PS Value')
  GROUP BY 1,2,3

),

qtd_targets_base_vp AS (

  SELECT
    crm_user_role_level_1  AS report_role_value,
    kpi_name,
    order_type_name,
    SUM(allocated_target)  AS qtd_target_value               --current_completed_quarters_targets
  FROM mart_sales_funnel_target
  JOIN dim_date
    ON mart_sales_funnel_target.target_month = dim_date.date_actual
  WHERE
      dim_date.fiscal_year = dim_date.current_fiscal_year
      AND dim_date.first_day_of_fiscal_quarter <= dim_date.current_first_day_of_fiscal_quarter
      AND kpi_name IN ('Net ARR', 'Churn', 'Contraction', 'New Logos', 'PS Value')
  GROUP BY 1,2,3

),

qtd_targets_base_avp AS (

  SELECT
    crm_user_role_level_2  AS report_role_value,
    kpi_name,
    order_type_name,
    SUM(allocated_target)  AS qtd_target_value               --current_completed_quarters_targets
  FROM mart_sales_funnel_target
  JOIN dim_date
    ON mart_sales_funnel_target.target_month = dim_date.date_actual
  WHERE
      dim_date.fiscal_year = dim_date.current_fiscal_year
      AND dim_date.first_day_of_fiscal_quarter <= dim_date.current_first_day_of_fiscal_quarter
      AND kpi_name IN ('Net ARR', 'Churn', 'Contraction', 'New Logos', 'PS Value')
  GROUP BY 1,2,3

),

-- bookings
prior_year_completed_quarters_bookings_base_vp AS (

  SELECT
      report_role_level_1                                                              AS report_role_value,
      order_type,
      SUM(net_arr)                                                                     AS prior_year_completed_quarters_bookings_value,   --last_fy_current_completed_bookings
      SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS prior_year_completed_quarters_bookings_new_logo_count,
      SUM(professional_services_value)                                                 AS prior_year_completed_quarters_bookings_ps_value
  FROM mart_crm_opportunity
  LEFT JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year - 1
      AND mart_crm_opportunity.close_fiscal_quarter_date <= DATEADD('year', -1, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

prior_year_completed_quarters_bookings_base_avp AS (

  SELECT
      report_role_level_2                AS report_role_value,
      order_type,
      SUM(net_arr)                       AS prior_year_completed_quarters_bookings_value,   --last_fy_current_completed_bookings
      SUM(new_logo_count)                AS prior_year_completed_quarters_bookings_new_logo_count,
      SUM(professional_services_value)   AS prior_year_completed_quarters_bookings_ps_value
  FROM mart_crm_opportunity
  LEFT JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year - 1
      AND mart_crm_opportunity.close_fiscal_quarter_date <= DATEADD('year', -1, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

ytd_bookings_base_vp AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS ytd_bookings_value,
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS ytd_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS ytd_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year
      AND mart_crm_opportunity.close_fiscal_quarter_date <= dim_date.current_first_day_of_fiscal_quarter
  GROUP BY 1,2

),

ytd_bookings_base_avp AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS ytd_bookings_value,
    SUM(new_logo_count)                AS ytd_bookings_new_logo_count,
    SUM(professional_services_value)   AS ytd_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year
      AND mart_crm_opportunity.close_fiscal_quarter_date <= dim_date.current_first_day_of_fiscal_quarter
  GROUP BY 1,2

),

current_fiscal_year_completed_quarters_bookings_base_vp AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS cfy_completed_quarters_bookings_value,
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS cfy_completed_quarters_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS cfy_completed_quarters_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year
      AND mart_crm_opportunity.close_fiscal_quarter_date < dim_date.current_first_day_of_fiscal_quarter
  GROUP BY 1,2

),

current_fiscal_year_completed_quarters_bookings_base_avp AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS cfy_completed_quarters_bookings_value,
    SUM(new_logo_count)                AS cfy_completed_quarters_bookings_new_logo_count,
    SUM(professional_services_value)   AS cfy_completed_quarters_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year
      AND mart_crm_opportunity.close_fiscal_quarter_date < dim_date.current_first_day_of_fiscal_quarter
  GROUP BY 1,2

),

prior_year_current_quarter_bookings_base_vp  AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS prior_year_current_quarter_bookings_value,         --last_year_same_quarter_bookings
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS prior_year_current_quarter_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS prior_year_current_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -4, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

prior_year_current_quarter_bookings_base_avp  AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS prior_year_current_quarter_bookings_value,         --last_year_same_quarter_bookings
    SUM(new_logo_count)                AS prior_year_current_quarter_bookings_new_logo_count,
    SUM(professional_services_value)   AS prior_year_current_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -4, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

prior_year_next_quarter_bookings_base_vp AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS prior_year_next_quarter_bookings_value,       --NQ_last_year_same_quarter_bookings
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS prior_year_next_quarter_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS prior_year_next_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -3, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

prior_year_next_quarter_bookings_base_avp AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS prior_year_next_quarter_bookings_value,       --NQ_last_year_same_quarter_bookings
    SUM(new_logo_count)                AS prior_year_next_quarter_bookings_new_logo_count,
    SUM(professional_services_value)   AS prior_year_next_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -3, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

current_quarter_bookings_base_vp AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS cq_bookings_value,
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS cq_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS cq_bookings_ps_value
  FROM mart_crm_opportunity
  LEFT JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year
      AND mart_crm_opportunity.close_fiscal_quarter_date = dim_date.current_first_day_of_fiscal_quarter
  GROUP BY 1,2

),

current_quarter_bookings_base_avp AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS cq_bookings_value,
    SUM(new_logo_count)                AS cq_bookings_new_logo_count,
    SUM(professional_services_value)   AS cq_bookings_ps_value
  FROM mart_crm_opportunity
  LEFT JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year
      AND mart_crm_opportunity.close_fiscal_quarter_date = dim_date.current_first_day_of_fiscal_quarter
  GROUP BY 1,2

),

two_years_ago_current_quarter_bookings_base_vp AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS two_years_ago_current_quarter_bookings_value,        --two_years_ago_same_quarter_bookings
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS two_years_ago_current_quarter_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS two_years_ago_current_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
  ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -8, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

two_years_ago_current_quarter_bookings_base_avp AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS two_years_ago_current_quarter_bookings_value,        --two_years_ago_same_quarter_bookings
    SUM(new_logo_count)                AS two_years_ago_current_quarter_bookings_new_logo_count,
    SUM(professional_services_value)   AS two_years_ago_current_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
  ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -8, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

two_years_ago_next_quarter_quarter_bookings_base_vp AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS two_years_ago_next_quarter_bookings_value,                --NQ_two_years_ago_same_quarter_bookings
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS two_years_ago_next_quarter_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS two_years_ago_next_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -7, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

two_years_ago_next_quarter_quarter_bookings_base_avp AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS two_years_ago_next_quarter_bookings_value,                --NQ_two_years_ago_same_quarter_bookings
    SUM(new_logo_count)                AS two_years_ago_next_quarter_bookings_new_logo_count,
    SUM(professional_services_value)   AS two_years_ago_next_quarter_bookings_ps_value
  FROM mart_crm_opportunity
  JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
      mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.close_fiscal_quarter_date = DATEADD('quarter', -7, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

two_years_ago_current_completed_quarters_bookings_base_vp AS (

  SELECT
    report_role_level_1                                                              AS report_role_value,
    order_type,
    SUM(net_arr)                                                                     AS two_years_ago_current_completed_quarters_bookings_value,           --two_years_ago_same_current_completed_bookings
    SUM(IFF(report_role_level_2 NOT IN ('SMB_AMER', 'SMB_EMEA'), new_logo_count, 0)) AS two_years_ago_current_completed_quarters_bookings_new_logo_count,
    SUM(professional_services_value)                                                 AS two_years_ago_current_completed_quarters_bookings_ps_value
  FROM mart_crm_opportunity
  LEFT JOIN dim_date
  ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year - 2
    AND mart_crm_opportunity.close_fiscal_quarter_date <= DATEADD('quarter', -8, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),

two_years_ago_current_completed_quarters_bookings_base_avp AS (

  SELECT
    report_role_level_2                AS report_role_value,
    order_type,
    SUM(net_arr)                       AS two_years_ago_current_completed_quarters_bookings_value,           --two_years_ago_same_current_completed_bookings
    SUM(new_logo_count)                AS two_years_ago_current_completed_quarters_bookings_new_logo_count,
    SUM(professional_services_value)   AS two_years_ago_current_completed_quarters_bookings_ps_value
  FROM mart_crm_opportunity
  LEFT JOIN dim_date
  ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE
    mart_crm_opportunity.is_booked_net_arr = TRUE
    AND mart_crm_opportunity.close_fiscal_year = dim_date.current_fiscal_year - 2
    AND mart_crm_opportunity.close_fiscal_quarter_date <= DATEADD('quarter', -8, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY 1,2

),


--------------------------------------- aggregations
current_quarter_forecasts_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(field_name = 'Forecasted Churn', cq_forecast_value, NULL))                                                       AS cq_forecast_churn,
    SUM(IFF(field_name = 'Gross Most Likely', cq_forecast_value, NULL))                                                      AS cq_forecast_gross_arr_most_likely,
    0                                                                                                                        AS cq_forecast_growth,
    SUM(IFF(field_name = 'Net Most Likely', cq_forecast_value, NULL))                                                        AS cq_forecast_net_arr_mostly_likely,
    SUM(IFF(field_name = 'New Logo Forecast', cq_forecast_value, NULL))                                                      AS cq_forecast_new_logo,
    SUM(IFF(field_name = 'Professional Services Most Likely', cq_forecast_value, NULL))                                      AS cq_forecast_professional_services_mostly_likely
  FROM current_quarter_forecasts_base_vp
  GROUP BY 1

),

current_quarter_forecasts_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(field_name = 'Forecasted Churn', cq_forecast_value, NULL))                                                       AS cq_forecast_churn,
    SUM(IFF(field_name = 'Gross Most Likely', cq_forecast_value, NULL))                                                      AS cq_forecast_gross_arr_most_likely,
    0                                                                                                                        AS cq_forecast_growth,
    SUM(IFF(field_name = 'Net Most Likely', cq_forecast_value, NULL))                                                        AS cq_forecast_net_arr_mostly_likely,
    SUM(IFF(field_name = 'New Logo Forecast', cq_forecast_value, NULL))                                                      AS cq_forecast_new_logo,
    SUM(IFF(field_name = 'Professional Services Most Likely', cq_forecast_value, NULL))                                      AS cq_forecast_professional_services_mostly_likely
  FROM current_quarter_forecasts_base_avp
  GROUP BY 1

),

next_quarter_forecasts_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(field_name = 'Forecasted Churn', nq_forecast_value, NULL))                                                       AS nq_forecast_churn,
    SUM(IFF(field_name = 'Gross Most Likely', nq_forecast_value, NULL))                                                      AS nq_forecast_gross_arr_most_likely,
    0                                                                                                                        AS nq_forecast_growth,
    SUM(IFF(field_name = 'Net Most Likely', nq_forecast_value, NULL))                                                        AS nq_forecast_net_arr_mostly_likely,
    SUM(IFF(field_name = 'New Logo Forecast', nq_forecast_value, NULL))                                                      AS nq_forecast_new_logo,
    SUM(IFF(field_name = 'Professional Services Most Likely', nq_forecast_value, NULL))                                      AS nq_forecast_professional_services_mostly_likely
  FROM next_quarter_forecasts_base_vp
  GROUP BY 1

),

next_quarter_forecasts_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(field_name = 'Forecasted Churn', nq_forecast_value, NULL))                                                       AS nq_forecast_churn,
    SUM(IFF(field_name = 'Gross Most Likely', nq_forecast_value, NULL))                                                      AS nq_forecast_gross_arr_most_likely,
    0                                                                                                                        AS nq_forecast_growth,
    SUM(IFF(field_name = 'Net Most Likely', nq_forecast_value, NULL))                                                        AS nq_forecast_net_arr_mostly_likely,
    SUM(IFF(field_name = 'New Logo Forecast', nq_forecast_value, NULL))                                                      AS nq_forecast_new_logo,
    SUM(IFF(field_name = 'Professional Services Most Likely', nq_forecast_value, NULL))                                      AS nq_forecast_professional_services_mostly_likely
  FROM next_quarter_forecasts_base_avp
  GROUP BY 1

),

current_quarter_targets_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name IN ('4. Contraction', '6. Churn - Final'), cq_target_value, NULL))        AS cq_target_churn,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name NOT IN ('4. Contraction', '6. Churn - Final'), cq_target_value, NULL))    AS cq_target_gross,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name IN ('2. New - Connected', '3. Growth'), cq_target_value, NULL))           AS cq_target_growth,
    SUM(IFF(kpi_name IN ('Net ARR', 'Churn', 'Contraction'), cq_target_value, NULL))                                           AS cq_target_net_arr,
    SUM(IFF(kpi_name = 'New Logos', cq_target_value, NULL))                                                                    AS cq_target_new_logo,
    SUM(IFF(kpi_name = 'PS Value', cq_target_value, NULL))                                                                     AS cq_target_professional_services
  FROM current_quarter_targets_base_vp
  GROUP BY 1

),

current_quarter_targets_avp AS (

  SELECT
    report_role_value,
    0                                                                AS cq_target_churn,
    0                                                                AS cq_target_gross,
    0                                                                AS cq_target_growth,
    SUM(IFF(kpi_name = 'Clari Net ARR AVP', cq_target_value, NULL))  AS cq_target_net_arr,
    SUM(IFF(kpi_name = 'New Logos', cq_target_value, NULL))          AS cq_target_new_logo,
    0                                                                AS cq_target_professional_services
  FROM current_quarter_targets_base_avp
  GROUP BY 1

),

next_quarter_targets_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name IN ('4. Contraction', '6. Churn - Final'), nq_target_value, NULL))        AS nq_target_churn,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name NOT IN ('4. Contraction', '6. Churn - Final'), nq_target_value, NULL))    AS nq_target_gross,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name IN ('2. New - Connected', '3. Growth'), nq_target_value, NULL))           AS nq_target_growth,
    SUM(IFF(kpi_name IN ('Net ARR', 'Churn', 'Contraction'), nq_target_value, NULL))                                           AS nq_target_net_arr,
    SUM(IFF(kpi_name = 'New Logos', nq_target_value, NULL))                                                                    AS nq_target_new_logo,
    SUM(IFF(kpi_name = 'PS Value', nq_target_value, NULL))                                                                     AS nq_target_professional_services
  FROM next_quarter_targets_base_vp
  GROUP BY 1

),

next_quarter_targets_avp AS (

  SELECT
    report_role_value,
    0                                                                AS nq_target_churn,
    0                                                                AS nq_target_gross,
    0                                                                AS nq_target_growth,
    SUM(IFF(kpi_name = 'Clari Net ARR AVP', nq_target_value, NULL))  AS nq_target_net_arr,
    SUM(IFF(kpi_name = 'New Logos', nq_target_value, NULL))          AS nq_target_new_logo,
    0                                                                AS nq_target_professional_services
  FROM next_quarter_targets_base_avp
  GROUP BY 1

),

qtd_targets_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name IN ('4. Contraction', '6. Churn - Final'), qtd_target_value, NULL))        AS qtd_target_churn,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name NOT IN ('4. Contraction', '6. Churn - Final'), qtd_target_value, NULL))    AS qtd_target_gross,
    SUM(IFF(kpi_name = 'Net ARR' AND order_type_name IN ('2. New - Connected', '3. Growth'), qtd_target_value, NULL))           AS qtd_target_growth,
    SUM(IFF(kpi_name IN ('Net ARR', 'Churn', 'Contraction'), qtd_target_value, NULL))                                           AS qtd_target_net_arr,
    SUM(IFF(kpi_name = 'New Logos', qtd_target_value, NULL))                                                                    AS qtd_target_new_logo,
    SUM(IFF(kpi_name = 'PS Value', qtd_target_value, NULL))                                                                     AS qtd_target_professional_services
  FROM qtd_targets_base_vp
  GROUP BY 1

),

qtd_targets_avp AS (

  SELECT
    report_role_value,
    0                                                                                  AS qtd_target_churn,
    0                                                                                  AS qtd_target_gross,
    0                                                                                  AS qtd_target_growth,
    SUM(IFF(kpi_name IN ('Net ARR', 'Churn', 'Contraction'), qtd_target_value, NULL))  AS qtd_target_net_arr,
    SUM(IFF(kpi_name = 'New Logos', qtd_target_value, NULL))                           AS qtd_target_new_logo,
    0                                                                                  AS qtd_target_professional_services
  FROM qtd_targets_base_avp
  GROUP BY 1

),

prior_year_completed_quarters_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), prior_year_completed_quarters_bookings_value, NULL))   AS prior_year_completed_quarters_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), prior_year_completed_quarters_bookings_value, NULL))   AS prior_year_completed_quarters_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), prior_year_completed_quarters_bookings_value, NULL))                           AS prior_year_completed_quarters_bookings_growth,
    SUM(prior_year_completed_quarters_bookings_value)                                                                                         AS prior_year_completed_quarters_bookings_net_arr,
    SUM(prior_year_completed_quarters_bookings_new_logo_count)                                                                                AS prior_year_completed_quarters_bookings_new_logo,
    SUM(prior_year_completed_quarters_bookings_ps_value)                                                                                      AS prior_year_completed_quarters_bookings_professional_services
  FROM prior_year_completed_quarters_bookings_base_vp
  GROUP BY 1

),

prior_year_completed_quarters_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), prior_year_completed_quarters_bookings_value, NULL))   AS prior_year_completed_quarters_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), prior_year_completed_quarters_bookings_value, NULL))   AS prior_year_completed_quarters_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), prior_year_completed_quarters_bookings_value, NULL))                           AS prior_year_completed_quarters_bookings_growth,
    SUM(prior_year_completed_quarters_bookings_value)                                                                                         AS prior_year_completed_quarters_bookings_net_arr,
    SUM(prior_year_completed_quarters_bookings_new_logo_count)                                                                                AS prior_year_completed_quarters_bookings_new_logo,
    SUM(prior_year_completed_quarters_bookings_ps_value)                                                                                      AS prior_year_completed_quarters_bookings_professional_services
  FROM prior_year_completed_quarters_bookings_base_avp
  GROUP BY 1

),

ytd_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), ytd_bookings_value, NULL))              AS ytd_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), ytd_bookings_value, NULL))              AS ytd_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), ytd_bookings_value, NULL))                                      AS ytd_bookings_growth,
    SUM(ytd_bookings_value)                                                                                                    AS ytd_bookings_net_arr,
    SUM(ytd_bookings_new_logo_count)                                                                                           AS ytd_bookings_new_logo,
    SUM(ytd_bookings_ps_value)                                                                                                 AS ytd_bookings_professional_services
  FROM ytd_bookings_base_vp
  GROUP BY 1

),

ytd_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), ytd_bookings_value, NULL))              AS ytd_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), ytd_bookings_value, NULL))              AS ytd_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), ytd_bookings_value, NULL))                                      AS ytd_bookings_growth,
    SUM(ytd_bookings_value)                                                                                                    AS ytd_bookings_net_arr,
    SUM(ytd_bookings_new_logo_count)                                                                                           AS ytd_bookings_new_logo,
    SUM(ytd_bookings_ps_value)                                                                                                 AS ytd_bookings_professional_services
  FROM ytd_bookings_base_avp
  GROUP BY 1

),

current_fiscal_year_completed_quarters_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), cfy_completed_quarters_bookings_value, NULL))             AS cfy_completed_quarters_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), cfy_completed_quarters_bookings_value, NULL))             AS cfy_completed_quarters_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), cfy_completed_quarters_bookings_value, NULL))                                     AS cfy_completed_quarters_bookings_growth,
    SUM(cfy_completed_quarters_bookings_value)                                                                                                   AS cfy_completed_quarters_bookings_net_arr,
    SUM(cfy_completed_quarters_bookings_new_logo_count)                                                                                          AS cfy_completed_quarters_bookings_new_logo,
    SUM(cfy_completed_quarters_bookings_ps_value)                                                                                                AS cfy_completed_quarters_bookings_professional_services
  FROM current_fiscal_year_completed_quarters_bookings_base_vp
  GROUP BY 1

),

current_fiscal_year_completed_quarters_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), cfy_completed_quarters_bookings_value, NULL))             AS cfy_completed_quarters_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), cfy_completed_quarters_bookings_value, NULL))             AS cfy_completed_quarters_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), cfy_completed_quarters_bookings_value, NULL))                                     AS cfy_completed_quarters_bookings_growth,
    SUM(cfy_completed_quarters_bookings_value)                                                                                                   AS cfy_completed_quarters_bookings_net_arr,
    SUM(cfy_completed_quarters_bookings_new_logo_count)                                                                                          AS cfy_completed_quarters_bookings_new_logo,
    SUM(cfy_completed_quarters_bookings_ps_value)                                                                                                AS cfy_completed_quarters_bookings_professional_services
  FROM current_fiscal_year_completed_quarters_bookings_base_avp
  GROUP BY 1

),

prior_year_current_quarter_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), prior_year_current_quarter_bookings_value, NULL))             AS prior_year_cq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), prior_year_current_quarter_bookings_value, NULL))             AS prior_year_cq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), prior_year_current_quarter_bookings_value, NULL))                                     AS prior_year_cq_bookings_growth,
    SUM(prior_year_current_quarter_bookings_value)                                                                                                   AS prior_year_cq_bookings_net_arr,
    SUM(prior_year_current_quarter_bookings_new_logo_count)                                                                                          AS prior_year_cq_bookings_new_logo,
    SUM(prior_year_current_quarter_bookings_ps_value)                                                                                                AS prior_year_cq_bookings_professional_services
  FROM prior_year_current_quarter_bookings_base_vp
  GROUP BY 1

),

prior_year_current_quarter_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), prior_year_current_quarter_bookings_value, NULL))             AS prior_year_cq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), prior_year_current_quarter_bookings_value, NULL))             AS prior_year_cq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), prior_year_current_quarter_bookings_value, NULL))                                     AS prior_year_cq_bookings_growth,
    SUM(prior_year_current_quarter_bookings_value)                                                                                                   AS prior_year_cq_bookings_net_arr,
    SUM(prior_year_current_quarter_bookings_new_logo_count)                                                                                          AS prior_year_cq_bookings_new_logo,
    SUM(prior_year_current_quarter_bookings_ps_value)                                                                                                AS prior_year_cq_bookings_professional_services
  FROM prior_year_current_quarter_bookings_base_avp
  GROUP BY 1

),


prior_year_next_quarter_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), prior_year_next_quarter_bookings_value, NULL))             AS prior_year_nq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), prior_year_next_quarter_bookings_value, NULL))             AS prior_year_nq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), prior_year_next_quarter_bookings_value, NULL))                                     AS prior_year_nq_bookings_growth,
    SUM(prior_year_next_quarter_bookings_value)                                                                                                   AS prior_year_nq_bookings_net_arr,
    SUM(prior_year_next_quarter_bookings_new_logo_count)                                                                                          AS prior_year_nq_bookings_new_logo,
    SUM(prior_year_next_quarter_bookings_ps_value)                                                                                                AS prior_year_nq_bookings_professional_services
  FROM prior_year_next_quarter_bookings_base_vp
  GROUP BY 1

),

prior_year_next_quarter_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), prior_year_next_quarter_bookings_value, NULL))             AS prior_year_nq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), prior_year_next_quarter_bookings_value, NULL))             AS prior_year_nq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), prior_year_next_quarter_bookings_value, NULL))                                     AS prior_year_nq_bookings_growth,
    SUM(prior_year_next_quarter_bookings_value)                                                                                                   AS prior_year_nq_bookings_net_arr,
    SUM(prior_year_next_quarter_bookings_new_logo_count)                                                                                          AS prior_year_nq_bookings_new_logo,
    SUM(prior_year_next_quarter_bookings_ps_value)                                                                                                AS prior_year_nq_bookings_professional_services
  FROM prior_year_next_quarter_bookings_base_avp
  GROUP BY 1

),

current_quarter_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), cq_bookings_value, NULL))             AS cq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), cq_bookings_value, NULL))             AS cq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), cq_bookings_value, NULL))                                     AS cq_bookings_growth,
    SUM(cq_bookings_value)                                                                                                   AS cq_bookings_net_arr,
    SUM(cq_bookings_new_logo_count)                                                                                          AS cq_bookings_new_logo,
    SUM(cq_bookings_ps_value)                                                                                                AS cq_bookings_professional_services
  FROM current_quarter_bookings_base_vp
  GROUP BY 1

),

current_quarter_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), cq_bookings_value, NULL))             AS cq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), cq_bookings_value, NULL))             AS cq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), cq_bookings_value, NULL))                                     AS cq_bookings_growth,
    SUM(cq_bookings_value)                                                                                                   AS cq_bookings_net_arr,
    SUM(cq_bookings_new_logo_count)                                                                                          AS cq_bookings_new_logo,
    SUM(cq_bookings_ps_value)                                                                                                AS cq_bookings_professional_services
  FROM current_quarter_bookings_base_avp
  GROUP BY 1

),

two_years_ago_current_quarter_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), two_years_ago_current_quarter_bookings_value, NULL))             AS two_years_ago_cq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), two_years_ago_current_quarter_bookings_value, NULL))             AS two_years_ago_cq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), two_years_ago_current_quarter_bookings_value, NULL))                                     AS two_years_ago_cq_bookings_growth,
    SUM(two_years_ago_current_quarter_bookings_value)                                                                                                   AS two_years_ago_cq_bookings_net_arr,
    SUM(two_years_ago_current_quarter_bookings_new_logo_count)                                                                                          AS two_years_ago_cq_bookings_new_logo,
    SUM(two_years_ago_current_quarter_bookings_ps_value)                                                                                                AS two_years_ago_cq_bookings_professional_services
  FROM two_years_ago_current_quarter_bookings_base_vp
  GROUP BY 1

),

two_years_ago_current_quarter_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), two_years_ago_current_quarter_bookings_value, NULL))             AS two_years_ago_cq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), two_years_ago_current_quarter_bookings_value, NULL))             AS two_years_ago_cq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), two_years_ago_current_quarter_bookings_value, NULL))                                     AS two_years_ago_cq_bookings_growth,
    SUM(two_years_ago_current_quarter_bookings_value)                                                                                                   AS two_years_ago_cq_bookings_net_arr,
    SUM(two_years_ago_current_quarter_bookings_new_logo_count)                                                                                          AS two_years_ago_cq_bookings_new_logo,
    SUM(two_years_ago_current_quarter_bookings_ps_value)                                                                                                AS two_years_ago_cq_bookings_professional_services
  FROM two_years_ago_current_quarter_bookings_base_avp
  GROUP BY 1

),

two_years_ago_next_quarter_quarter_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), two_years_ago_next_quarter_bookings_value, NULL))             AS two_years_ago_nq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), two_years_ago_next_quarter_bookings_value, NULL))             AS two_years_ago_nq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), two_years_ago_next_quarter_bookings_value, NULL))                                     AS two_years_ago_nq_bookings_growth,
    SUM(two_years_ago_next_quarter_bookings_value)                                                                                                   AS two_years_ago_nq_bookings_net_arr,
    SUM(two_years_ago_next_quarter_bookings_new_logo_count)                                                                                          AS two_years_ago_nq_bookings_new_logo,
    SUM(two_years_ago_next_quarter_bookings_ps_value)                                                                                                AS two_years_ago_nq_bookings_professional_services
  FROM two_years_ago_next_quarter_quarter_bookings_base_vp
  GROUP BY 1

),

two_years_ago_next_quarter_quarter_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), two_years_ago_next_quarter_bookings_value, NULL))             AS two_years_ago_nq_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), two_years_ago_next_quarter_bookings_value, NULL))             AS two_years_ago_nq_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), two_years_ago_next_quarter_bookings_value, NULL))                                     AS two_years_ago_nq_bookings_growth,
    SUM(two_years_ago_next_quarter_bookings_value)                                                                                                   AS two_years_ago_nq_bookings_net_arr,
    SUM(two_years_ago_next_quarter_bookings_new_logo_count)                                                                                          AS two_years_ago_nq_bookings_new_logo,
    SUM(two_years_ago_next_quarter_bookings_ps_value)                                                                                                AS two_years_ago_nq_bookings_professional_services
  FROM two_years_ago_next_quarter_quarter_bookings_base_avp
  GROUP BY 1

),

two_years_ago_current_completed_quarters_bookings_vp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), two_years_ago_current_completed_quarters_bookings_value, NULL))             AS two_years_ago_current_completed_quarters_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), two_years_ago_current_completed_quarters_bookings_value, NULL))             AS two_years_ago_current_completed_quarters_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), two_years_ago_current_completed_quarters_bookings_value, NULL))                                     AS two_years_ago_current_completed_quarters_bookings_growth,
    SUM(two_years_ago_current_completed_quarters_bookings_value)                                                                                                   AS two_years_ago_current_completed_quarters_bookings_net_arr,
    SUM(two_years_ago_current_completed_quarters_bookings_new_logo_count)                                                                                          AS two_years_ago_current_completed_quarters_bookings_new_logo,
    SUM(two_years_ago_current_completed_quarters_bookings_ps_value)                                                                                                AS two_years_ago_current_completed_quarters_bookings_professional_services
  FROM two_years_ago_current_completed_quarters_bookings_base_vp
  GROUP BY 1

),

two_years_ago_current_completed_quarters_bookings_avp AS (

  SELECT
    report_role_value,
    SUM(IFF(order_type IN ('4. Contraction','5. Churn - Partial', '6. Churn - Final'), two_years_ago_current_completed_quarters_bookings_value, NULL))             AS two_years_ago_current_completed_quarters_bookings_churn,
    SUM(IFF(order_type IN ('1. New - First Order', '2. New - Connected', '3. Growth'), two_years_ago_current_completed_quarters_bookings_value, NULL))             AS two_years_ago_current_completed_quarters_bookings_gross,
    SUM(IFF(order_type IN ('2. New - Connected', '3. Growth'), two_years_ago_current_completed_quarters_bookings_value, NULL))                                     AS two_years_ago_current_completed_quarters_bookings_growth,
    SUM(two_years_ago_current_completed_quarters_bookings_value)                                                                                                   AS two_years_ago_current_completed_quarters_bookings_net_arr,
    SUM(two_years_ago_current_completed_quarters_bookings_new_logo_count)                                                                                          AS two_years_ago_current_completed_quarters_bookings_new_logo,
    SUM(two_years_ago_current_completed_quarters_bookings_ps_value)                                                                                                AS two_years_ago_current_completed_quarters_bookings_professional_services
  FROM two_years_ago_current_completed_quarters_bookings_base_avp
  GROUP BY 1

),

joined_vp AS (

  SELECT
    'report_role_level_1'                                                              AS report_role_level, 
    scaffold_vp.report_role_value,
    scaffold_vp.report_geo_pubsec_segment,

    current_quarter_forecasts_vp.cq_forecast_churn,
    current_quarter_forecasts_vp.cq_forecast_gross_arr_most_likely,
    current_quarter_forecasts_vp.cq_forecast_growth,
    current_quarter_forecasts_vp.cq_forecast_net_arr_mostly_likely,
    current_quarter_forecasts_vp.cq_forecast_new_logo,
    current_quarter_forecasts_vp.cq_forecast_professional_services_mostly_likely,

    next_quarter_forecasts_vp.nq_forecast_churn,
    next_quarter_forecasts_vp.nq_forecast_gross_arr_most_likely,
    next_quarter_forecasts_vp.nq_forecast_growth,
    next_quarter_forecasts_vp.nq_forecast_net_arr_mostly_likely,
    next_quarter_forecasts_vp.nq_forecast_new_logo,
    next_quarter_forecasts_vp.nq_forecast_professional_services_mostly_likely,

    current_quarter_targets_vp.cq_target_churn,
    current_quarter_targets_vp.cq_target_gross,
    current_quarter_targets_vp.cq_target_growth,
    current_quarter_targets_vp.cq_target_net_arr,
    current_quarter_targets_vp.cq_target_new_logo,
    current_quarter_targets_vp.cq_target_professional_services,    

    next_quarter_targets_vp.nq_target_churn,
    next_quarter_targets_vp.nq_target_gross,
    next_quarter_targets_vp.nq_target_growth,
    next_quarter_targets_vp.nq_target_net_arr,
    next_quarter_targets_vp.nq_target_new_logo,
    next_quarter_targets_vp.nq_target_professional_services,

    qtd_targets_vp.qtd_target_churn,
    qtd_targets_vp.qtd_target_gross,
    qtd_targets_vp.qtd_target_growth,
    qtd_targets_vp.qtd_target_net_arr,
    qtd_targets_vp.qtd_target_new_logo,
    qtd_targets_vp.qtd_target_professional_services,

    current_quarter_bookings_vp.cq_bookings_churn,
    current_quarter_bookings_vp.cq_bookings_gross,
    current_quarter_bookings_vp.cq_bookings_growth,
    current_quarter_bookings_vp.cq_bookings_net_arr,
    current_quarter_bookings_vp.cq_bookings_new_logo,
    current_quarter_bookings_vp.cq_bookings_professional_services,

    ytd_bookings_vp.ytd_bookings_churn,
    ytd_bookings_vp.ytd_bookings_gross,
    ytd_bookings_vp.ytd_bookings_growth,
    ytd_bookings_vp.ytd_bookings_net_arr,
    ytd_bookings_vp.ytd_bookings_new_logo,
    ytd_bookings_vp.ytd_bookings_professional_services,

    current_fiscal_year_completed_quarters_bookings_vp.cfy_completed_quarters_bookings_churn,
    current_fiscal_year_completed_quarters_bookings_vp.cfy_completed_quarters_bookings_gross,
    current_fiscal_year_completed_quarters_bookings_vp.cfy_completed_quarters_bookings_growth,
    current_fiscal_year_completed_quarters_bookings_vp.cfy_completed_quarters_bookings_net_arr,
    current_fiscal_year_completed_quarters_bookings_vp.cfy_completed_quarters_bookings_new_logo,
    current_fiscal_year_completed_quarters_bookings_vp.cfy_completed_quarters_bookings_professional_services,

    prior_year_current_quarter_bookings_vp.prior_year_cq_bookings_churn,
    prior_year_current_quarter_bookings_vp.prior_year_cq_bookings_gross,
    prior_year_current_quarter_bookings_vp.prior_year_cq_bookings_growth,
    prior_year_current_quarter_bookings_vp.prior_year_cq_bookings_net_arr,
    prior_year_current_quarter_bookings_vp.prior_year_cq_bookings_new_logo,
    prior_year_current_quarter_bookings_vp.prior_year_cq_bookings_professional_services,

    prior_year_next_quarter_bookings_vp.prior_year_nq_bookings_churn,
    prior_year_next_quarter_bookings_vp.prior_year_nq_bookings_gross,
    prior_year_next_quarter_bookings_vp.prior_year_nq_bookings_growth,
    prior_year_next_quarter_bookings_vp.prior_year_nq_bookings_net_arr,
    prior_year_next_quarter_bookings_vp.prior_year_nq_bookings_new_logo,
    prior_year_next_quarter_bookings_vp.prior_year_nq_bookings_professional_services,

    prior_year_completed_quarters_bookings_vp.prior_year_completed_quarters_bookings_churn,
    prior_year_completed_quarters_bookings_vp.prior_year_completed_quarters_bookings_gross,
    prior_year_completed_quarters_bookings_vp.prior_year_completed_quarters_bookings_growth,
    prior_year_completed_quarters_bookings_vp.prior_year_completed_quarters_bookings_net_arr,
    prior_year_completed_quarters_bookings_vp.prior_year_completed_quarters_bookings_new_logo,
    prior_year_completed_quarters_bookings_vp.prior_year_completed_quarters_bookings_professional_services,

    two_years_ago_current_quarter_bookings_vp.two_years_ago_cq_bookings_churn,
    two_years_ago_current_quarter_bookings_vp.two_years_ago_cq_bookings_gross,
    two_years_ago_current_quarter_bookings_vp.two_years_ago_cq_bookings_growth,
    two_years_ago_current_quarter_bookings_vp.two_years_ago_cq_bookings_net_arr,
    two_years_ago_current_quarter_bookings_vp.two_years_ago_cq_bookings_new_logo,
    two_years_ago_current_quarter_bookings_vp.two_years_ago_cq_bookings_professional_services,

    two_years_ago_next_quarter_quarter_bookings_vp.two_years_ago_nq_bookings_churn,
    two_years_ago_next_quarter_quarter_bookings_vp.two_years_ago_nq_bookings_gross,
    two_years_ago_next_quarter_quarter_bookings_vp.two_years_ago_nq_bookings_growth,
    two_years_ago_next_quarter_quarter_bookings_vp.two_years_ago_nq_bookings_net_arr,
    two_years_ago_next_quarter_quarter_bookings_vp.two_years_ago_nq_bookings_new_logo,
    two_years_ago_next_quarter_quarter_bookings_vp.two_years_ago_nq_bookings_professional_services,

    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_churn,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_gross,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_growth,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_net_arr,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_new_logo,
    two_years_ago_current_completed_quarters_bookings_vp.two_years_ago_current_completed_quarters_bookings_professional_services

  FROM scaffold_vp
  LEFT JOIN current_quarter_forecasts_vp
    ON scaffold_vp.report_role_value = current_quarter_forecasts_vp.report_role_value
  LEFT JOIN next_quarter_forecasts_vp
    ON scaffold_vp.report_role_value = next_quarter_forecasts_vp.report_role_value
  LEFT JOIN current_quarter_targets_vp
    ON scaffold_vp.report_role_value = current_quarter_targets_vp.report_role_value
  LEFT JOIN next_quarter_targets_vp
    ON scaffold_vp.report_role_value = next_quarter_targets_vp.report_role_value
  LEFT JOIN qtd_targets_vp
    ON scaffold_vp.report_role_value = qtd_targets_vp.report_role_value
  LEFT JOIN current_quarter_bookings_vp
    ON scaffold_vp.report_role_value = current_quarter_bookings_vp.report_role_value
  LEFT JOIN ytd_bookings_vp
    ON scaffold_vp.report_role_value = ytd_bookings_vp.report_role_value
  LEFT JOIN current_fiscal_year_completed_quarters_bookings_vp
    ON scaffold_vp.report_role_value = current_fiscal_year_completed_quarters_bookings_vp.report_role_value
  LEFT JOIN prior_year_current_quarter_bookings_vp
    ON scaffold_vp.report_role_value = prior_year_current_quarter_bookings_vp.report_role_value
  LEFT JOIN prior_year_next_quarter_bookings_vp
    ON scaffold_vp.report_role_value = prior_year_next_quarter_bookings_vp.report_role_value
  LEFT JOIN prior_year_completed_quarters_bookings_vp
    ON scaffold_vp.report_role_value = prior_year_completed_quarters_bookings_vp.report_role_value
  LEFT JOIN two_years_ago_current_quarter_bookings_vp
    ON scaffold_vp.report_role_value = two_years_ago_current_quarter_bookings_vp.report_role_value
  LEFT JOIN two_years_ago_next_quarter_quarter_bookings_vp
    ON scaffold_vp.report_role_value = two_years_ago_next_quarter_quarter_bookings_vp.report_role_value
  LEFT JOIN two_years_ago_current_completed_quarters_bookings_vp
    ON scaffold_vp.report_role_value = two_years_ago_current_completed_quarters_bookings_vp.report_role_value
  WHERE 
    scaffold_vp.report_role_value IN ('AMER', 'EMEA', 'APJ', 'SMB')
    AND scaffold_vp.report_geo_pubsec_segment != 'AMER-PUBSEC'

),

joined_avp AS (

  SELECT 
    'report_role_level_2'                                                              AS report_role_level,
    scaffold_avp.report_role_value,
    scaffold_avp.report_geo_pubsec_segment,

    current_quarter_forecasts_avp.cq_forecast_churn,
    current_quarter_forecasts_avp.cq_forecast_gross_arr_most_likely,
    current_quarter_forecasts_avp.cq_forecast_growth,
    current_quarter_forecasts_avp.cq_forecast_net_arr_mostly_likely,
    current_quarter_forecasts_avp.cq_forecast_new_logo,
    current_quarter_forecasts_avp.cq_forecast_professional_services_mostly_likely,

    next_quarter_forecasts_avp.nq_forecast_churn,
    next_quarter_forecasts_avp.nq_forecast_gross_arr_most_likely,
    next_quarter_forecasts_avp.nq_forecast_growth,
    next_quarter_forecasts_avp.nq_forecast_net_arr_mostly_likely,
    next_quarter_forecasts_avp.nq_forecast_new_logo,
    next_quarter_forecasts_avp.nq_forecast_professional_services_mostly_likely,

    current_quarter_targets_avp.cq_target_churn,
    current_quarter_targets_avp.cq_target_gross,
    current_quarter_targets_avp.cq_target_growth,
    current_quarter_targets_avp.cq_target_net_arr,
    current_quarter_targets_avp.cq_target_new_logo,
    current_quarter_targets_avp.cq_target_professional_services,    

    next_quarter_targets_avp.nq_target_churn,
    next_quarter_targets_avp.nq_target_gross,
    next_quarter_targets_avp.nq_target_growth,
    next_quarter_targets_avp.nq_target_net_arr,
    next_quarter_targets_avp.nq_target_new_logo,
    next_quarter_targets_avp.nq_target_professional_services,

    qtd_targets_avp.qtd_target_churn,
    qtd_targets_avp.qtd_target_gross,
    qtd_targets_avp.qtd_target_growth,
    qtd_targets_avp.qtd_target_net_arr,
    qtd_targets_avp.qtd_target_new_logo,
    qtd_targets_avp.qtd_target_professional_services,

    current_quarter_bookings_avp.cq_bookings_churn,
    current_quarter_bookings_avp.cq_bookings_gross,
    current_quarter_bookings_avp.cq_bookings_growth,
    current_quarter_bookings_avp.cq_bookings_net_arr,
    current_quarter_bookings_avp.cq_bookings_new_logo,
    current_quarter_bookings_avp.cq_bookings_professional_services,

    ytd_bookings_avp.ytd_bookings_churn,
    ytd_bookings_avp.ytd_bookings_gross,
    ytd_bookings_avp.ytd_bookings_growth,
    ytd_bookings_avp.ytd_bookings_net_arr,
    ytd_bookings_avp.ytd_bookings_new_logo,
    ytd_bookings_avp.ytd_bookings_professional_services,

    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_churn,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_gross,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_growth,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_net_arr,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_new_logo,
    current_fiscal_year_completed_quarters_bookings_avp.cfy_completed_quarters_bookings_professional_services,

    prior_year_current_quarter_bookings_avp.prior_year_cq_bookings_churn,
    prior_year_current_quarter_bookings_avp.prior_year_cq_bookings_gross,
    prior_year_current_quarter_bookings_avp.prior_year_cq_bookings_growth,
    prior_year_current_quarter_bookings_avp.prior_year_cq_bookings_net_arr,
    prior_year_current_quarter_bookings_avp.prior_year_cq_bookings_new_logo,
    prior_year_current_quarter_bookings_avp.prior_year_cq_bookings_professional_services,

    prior_year_next_quarter_bookings_avp.prior_year_nq_bookings_churn,
    prior_year_next_quarter_bookings_avp.prior_year_nq_bookings_gross,
    prior_year_next_quarter_bookings_avp.prior_year_nq_bookings_growth,
    prior_year_next_quarter_bookings_avp.prior_year_nq_bookings_net_arr,
    prior_year_next_quarter_bookings_avp.prior_year_nq_bookings_new_logo,
    prior_year_next_quarter_bookings_avp.prior_year_nq_bookings_professional_services,

    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_churn,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_gross,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_growth,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_net_arr,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_new_logo,
    prior_year_completed_quarters_bookings_avp.prior_year_completed_quarters_bookings_professional_services,

    two_years_ago_current_quarter_bookings_avp.two_years_ago_cq_bookings_churn,
    two_years_ago_current_quarter_bookings_avp.two_years_ago_cq_bookings_gross,
    two_years_ago_current_quarter_bookings_avp.two_years_ago_cq_bookings_growth,
    two_years_ago_current_quarter_bookings_avp.two_years_ago_cq_bookings_net_arr,
    two_years_ago_current_quarter_bookings_avp.two_years_ago_cq_bookings_new_logo,
    two_years_ago_current_quarter_bookings_avp.two_years_ago_cq_bookings_professional_services,

    two_years_ago_next_quarter_quarter_bookings_avp.two_years_ago_nq_bookings_churn,
    two_years_ago_next_quarter_quarter_bookings_avp.two_years_ago_nq_bookings_gross,
    two_years_ago_next_quarter_quarter_bookings_avp.two_years_ago_nq_bookings_growth,
    two_years_ago_next_quarter_quarter_bookings_avp.two_years_ago_nq_bookings_net_arr,
    two_years_ago_next_quarter_quarter_bookings_avp.two_years_ago_nq_bookings_new_logo,
    two_years_ago_next_quarter_quarter_bookings_avp.two_years_ago_nq_bookings_professional_services,

    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_churn,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_gross,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_growth,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_net_arr,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_new_logo,
    two_years_ago_current_completed_quarters_bookings_avp.two_years_ago_current_completed_quarters_bookings_professional_services

  FROM scaffold_avp
  LEFT JOIN current_quarter_forecasts_avp
    ON scaffold_avp.report_role_value = current_quarter_forecasts_avp.report_role_value
  LEFT JOIN next_quarter_forecasts_avp
    ON scaffold_avp.report_role_value = next_quarter_forecasts_avp.report_role_value
  LEFT JOIN current_quarter_targets_avp
    ON scaffold_avp.report_role_value = current_quarter_targets_avp.report_role_value
  LEFT JOIN next_quarter_targets_avp
    ON scaffold_avp.report_role_value = next_quarter_targets_avp.report_role_value
  LEFT JOIN qtd_targets_avp
    ON scaffold_avp.report_role_value = qtd_targets_avp.report_role_value
  LEFT JOIN current_quarter_bookings_avp
    ON scaffold_avp.report_role_value = current_quarter_bookings_avp.report_role_value
  LEFT JOIN ytd_bookings_avp
    ON scaffold_avp.report_role_value = ytd_bookings_avp.report_role_value
  LEFT JOIN current_fiscal_year_completed_quarters_bookings_avp
    ON scaffold_avp.report_role_value = current_fiscal_year_completed_quarters_bookings_avp.report_role_value
  LEFT JOIN prior_year_current_quarter_bookings_avp
    ON scaffold_avp.report_role_value = prior_year_current_quarter_bookings_avp.report_role_value
  LEFT JOIN prior_year_next_quarter_bookings_avp
    ON scaffold_avp.report_role_value = prior_year_next_quarter_bookings_avp.report_role_value
  LEFT JOIN prior_year_completed_quarters_bookings_avp
    ON scaffold_avp.report_role_value = prior_year_completed_quarters_bookings_avp.report_role_value
  LEFT JOIN two_years_ago_current_quarter_bookings_avp
    ON scaffold_avp.report_role_value = two_years_ago_current_quarter_bookings_avp.report_role_value
  LEFT JOIN two_years_ago_next_quarter_quarter_bookings_avp
    ON scaffold_avp.report_role_value = two_years_ago_next_quarter_quarter_bookings_avp.report_role_value
  LEFT JOIN two_years_ago_current_completed_quarters_bookings_avp
    ON scaffold_avp.report_role_value = two_years_ago_current_completed_quarters_bookings_avp.report_role_value
  WHERE 
    scaffold_avp.report_role_value NOT LIKE 'SMB%'
    AND scaffold_avp.report_role_value NOT IN ('AMER', 'EMEA', 'APJ', 'PUBSEC', 'EMEA_RUS')
    AND scaffold_avp.report_geo_pubsec_segment NOT IN ('BDR', 'COMM', 'ENTG', 'GLOBAL', 'PUBSEC-PUBSEC', 'SDR', 'VP', 'Missing crm_user_geo_pubsec_segment')

),

unioned AS (

  SELECT * FROM joined_vp
  UNION
  SELECT * FROM joined_avp

)

SELECT *
FROM unioned