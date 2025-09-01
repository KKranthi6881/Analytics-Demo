{{ simple_cte([
    ('dim_date', 'dim_date'),
    ('opportunity', 'mart_crm_opportunity_daily_snapshot')
]) }},

starting_pipe_current_q AS (

    SELECT
      opportunity.dim_crm_opportunity_id,
      opportunity.close_fiscal_quarter_date,
      opportunity.close_fiscal_quarter_name,
      opportunity.net_arr                              AS open_pipe_net_arr,

      opportunity.professional_services_value          AS open_pipe_professional_services_value,
      opportunity.investment_services_value            AS open_pipe_investment_services_value,
      opportunity.report_role_level_1,
      opportunity.report_role_level_2,
      opportunity.report_role_level_3,
      opportunity.report_geo_pubsec_segment,
      opportunity.forecast_category_name,
      opportunity.sales_qualified_source_name,
      DATEDIFF(
        'quarter', 
        opportunity.close_fiscal_quarter_date, 
        dim_date.current_first_day_of_fiscal_quarter
      )                                                AS relative_quarter
    FROM opportunity
    LEFT JOIN dim_date
      ON opportunity.snapshot_date = dim_date.date_actual
    WHERE
      dim_date.is_third_business_day_of_fiscal_quarter = TRUE
      AND opportunity.is_eligible_open_pipeline = TRUE
      AND (opportunity.close_fiscal_quarter_date <= dim_date.current_first_day_of_fiscal_quarter
      AND opportunity.close_fiscal_quarter_date >= DATEADD('quarter', -5, dim_date.current_first_day_of_fiscal_quarter))
      AND opportunity.snapshot_fiscal_quarter_date = opportunity.close_fiscal_quarter_date
),

summary_starting AS (

    SELECT
      close_fiscal_quarter_date,
      close_fiscal_quarter_name,
      report_role_level_1,
      report_role_level_2,
      report_role_level_3,
      report_geo_pubsec_segment,
      forecast_category_name,
      sales_qualified_source_name,
      relative_quarter,
      SUM(open_pipe_net_arr)                                   AS open_pipe_net_arr,
      SUM(open_pipe_professional_services_value)               AS open_pipe_professional_services_value,
      SUM(open_pipe_investment_services_value)                 AS open_pipe_investment_services_value
    FROM starting_pipe_current_q
    GROUP BY ALL

),

-- Create date spine with current_day_of_fiscal_quarter_normalised
date_spine AS (

    SELECT
      dim_date.week_of_fiscal_quarter_normalised,
      MAX(dim_date.current_week_of_fiscal_quarter_normalised) AS current_week_of_fiscal_quarter_normalised,

      -- WIP documentation current_week_snap_true logic
      MAX(
          CASE
            WHEN dim_date.week_of_fiscal_quarter_normalised = dim_date.current_week_of_fiscal_quarter_normalised
            THEN dim_date_current.day_of_week - 1
          END
      ) >= 3                                                  AS current_week_snap_true
    FROM dim_date
    LEFT JOIN dim_date AS dim_date_current
      ON dim_date.current_date_actual = dim_date_current.date_actual
    WHERE dim_date_current.day_of_fiscal_quarter_normalised BETWEEN 1 AND 90
    GROUP BY ALL

),

-- Cross join to create full spine with all dimension combinations and all days
full_spine AS (

    SELECT
      date_spine.week_of_fiscal_quarter_normalised,
      date_spine.current_week_of_fiscal_quarter_normalised,
      date_spine.current_week_snap_true,
      summary_starting.close_fiscal_quarter_date,
      summary_starting.close_fiscal_quarter_name,
      summary_starting.report_role_level_1,
      summary_starting.report_role_level_2,
      summary_starting.report_role_level_3,
      summary_starting.report_geo_pubsec_segment,
      summary_starting.forecast_category_name,
      summary_starting.sales_qualified_source_name,
      summary_starting.relative_quarter,
      summary_starting.open_pipe_net_arr,
      summary_starting.open_pipe_professional_services_value,
      summary_starting.open_pipe_investment_services_value
    FROM summary_starting
    CROSS JOIN date_spine
)
,

ending_state_current_q_pushes AS (

    SELECT
      starting.dim_crm_opportunity_id,
      starting.close_fiscal_quarter_date,
      starting.close_fiscal_quarter_name,
      starting.report_role_level_1,
      starting.report_role_level_2,
      starting.report_role_level_3,
      starting.report_geo_pubsec_segment,
      starting.forecast_category_name,
      starting.sales_qualified_source_name,
      starting.relative_quarter,
      dim_date.week_of_fiscal_quarter_normalised,
      opportunity.net_arr                                     AS pushed_pipe_net_arr,
      opportunity.professional_services_value                 AS pushed_pipe_professional_services_value,
      opportunity.investment_services_value                   AS pushed_pipe_investment_services_value
    FROM starting_pipe_current_q AS starting  -- Only opportunities from starting pipeline
    INNER JOIN opportunity
        ON starting.dim_crm_opportunity_id = opportunity.dim_crm_opportunity_id
    LEFT JOIN dim_date
        ON opportunity.snapshot_date = dim_date.date_actual
    WHERE
      opportunity.close_fiscal_quarter_date > starting.close_fiscal_quarter_date
      AND (opportunity.is_eligible_open_pipeline = TRUE 
            OR opportunity.is_lost = TRUE 
            OR opportunity.is_won = TRUE)
      AND opportunity.snapshot_fiscal_quarter_date = starting.close_fiscal_quarter_date
      AND dim_date.day_of_week = 3

),

pushes_by_day AS (

    SELECT
      week_of_fiscal_quarter_normalised,
      close_fiscal_quarter_date,
      close_fiscal_quarter_name,
      report_role_level_1,
      report_role_level_2,
      report_role_level_3,
      report_geo_pubsec_segment,
      forecast_category_name,
      sales_qualified_source_name,
      relative_quarter,
      SUM(pushed_pipe_net_arr)                            AS pushed_qtd,
      SUM(pushed_pipe_professional_services_value)        AS pushed_pipe_professional_services_value_qtd,
      SUM(pushed_pipe_investment_services_value)          AS pushed_pipe_investment_services_value_qtd
    FROM ending_state_current_q_pushes
    GROUP BY ALL

),


ending_state_current_q_bookings AS (

    SELECT

      starting.dim_crm_opportunity_id,
      starting.close_fiscal_quarter_date,
      starting.close_fiscal_quarter_name,
      starting.report_role_level_1,
      starting.report_role_level_2,
      starting.report_role_level_3,
      starting.report_geo_pubsec_segment,
      starting.forecast_category_name,
      starting.sales_qualified_source_name,
      starting.relative_quarter,
      dim_date.week_of_fiscal_quarter_normalised,
      opportunity.net_arr                                AS booked_net_arr,
      opportunity.professional_services_value            AS booked_professional_services_value,
      opportunity.investment_services_value              AS booked_investment_services_value
    FROM starting_pipe_current_q AS starting  -- Only opportunities from starting pipeline
    INNER JOIN opportunity
        ON starting.dim_crm_opportunity_id = opportunity.dim_crm_opportunity_id
    LEFT JOIN dim_date
        ON opportunity.snapshot_date = dim_date.date_actual
    WHERE
        opportunity.fpa_master_bookings_flag = TRUE
        
        -- Must have closed in the quarter it was forecast for
        AND opportunity.close_fiscal_quarter_date = starting.close_fiscal_quarter_date
        AND opportunity.snapshot_fiscal_quarter_date = opportunity.close_fiscal_quarter_date
        AND dim_date.day_of_week = 3
        AND opportunity.close_date <= opportunity.snapshot_date

),

bookings_by_day AS (

    SELECT
      week_of_fiscal_quarter_normalised,
      close_fiscal_quarter_date,
      close_fiscal_quarter_name,
      report_role_level_1,
      report_role_level_2,
      report_role_level_3,
      report_geo_pubsec_segment,
      forecast_category_name,
      sales_qualified_source_name,
      relative_quarter,
      SUM(booked_net_arr)                                  AS booked_qtd,
      SUM(booked_professional_services_value)              AS booked_professional_services_value_qtd,
      SUM(booked_investment_services_value)                AS booked_investment_services_value_qtd
    FROM ending_state_current_q_bookings
    GROUP BY ALL

),

final AS (

  SELECT
    full_spine.week_of_fiscal_quarter_normalised,
    full_spine.current_week_of_fiscal_quarter_normalised,
    full_spine.current_week_snap_true,
    full_spine.relative_quarter,
    full_spine.close_fiscal_quarter_name,
    full_spine.report_role_level_1,
    full_spine.report_role_level_2,
    full_spine.report_role_level_3,
    full_spine.report_geo_pubsec_segment,
    full_spine.forecast_category_name,
    full_spine.sales_qualified_source_name,
    full_spine.open_pipe_net_arr                         AS starting_open_pipe,
    full_spine.open_pipe_professional_services_value     AS starting_open_pipe_professional_services_value,
    full_spine.open_pipe_investment_services_value       AS starting_open_pipe_investment_services_value,
    COALESCE(
      SUM(pushes_by_day.pushed_qtd), 0
    )                                                    AS pushed_pipe_net_arr_qtd,
    COALESCE(
        SUM(bookings_by_day.booked_qtd), 0
    )                                                    AS booked_pipe_net_arr_qtd,
    COALESCE(
      SUM(pushes_by_day.pushed_pipe_professional_services_value_qtd), 0
    )                                                    AS pushed_pipe_professional_services_value_qtd,
    COALESCE(
      SUM(bookings_by_day.booked_professional_services_value_qtd), 0
    )                                                    AS booked_professional_services_value_qtd,
    COALESCE(
      SUM(pushes_by_day.pushed_pipe_investment_services_value_qtd), 0
    )                                                    AS pushed_pipe_investment_services_value_qtd,
    COALESCE(
      SUM(bookings_by_day.booked_investment_services_value_qtd), 0
    )                                                    AS booked_investment_services_value_qtd
  FROM full_spine
  LEFT JOIN pushes_by_day
      ON full_spine.week_of_fiscal_quarter_normalised = pushes_by_day.week_of_fiscal_quarter_normalised
      AND full_spine.close_fiscal_quarter_date = pushes_by_day.close_fiscal_quarter_date
      AND full_spine.close_fiscal_quarter_name = pushes_by_day.close_fiscal_quarter_name
      AND full_spine.report_role_level_1 = pushes_by_day.report_role_level_1
      AND full_spine.report_role_level_2 = pushes_by_day.report_role_level_2
      AND full_spine.report_role_level_3 = pushes_by_day.report_role_level_3
      AND full_spine.report_geo_pubsec_segment = pushes_by_day.report_geo_pubsec_segment
      AND full_spine.forecast_category_name = pushes_by_day.forecast_category_name
      AND full_spine.relative_quarter = pushes_by_day.relative_quarter
      AND full_spine.sales_qualified_source_name = pushes_by_day.sales_qualified_source_name
  LEFT JOIN bookings_by_day
      ON full_spine.week_of_fiscal_quarter_normalised = bookings_by_day.week_of_fiscal_quarter_normalised
      AND full_spine.close_fiscal_quarter_date = bookings_by_day.close_fiscal_quarter_date
      AND full_spine.close_fiscal_quarter_name = bookings_by_day.close_fiscal_quarter_name
      AND full_spine.report_role_level_1 = bookings_by_day.report_role_level_1
      AND full_spine.report_role_level_2 = bookings_by_day.report_role_level_2
      AND full_spine.report_role_level_3 = bookings_by_day.report_role_level_3
      AND full_spine.report_geo_pubsec_segment = bookings_by_day.report_geo_pubsec_segment
      AND full_spine.forecast_category_name = bookings_by_day.forecast_category_name
      AND full_spine.relative_quarter = bookings_by_day.relative_quarter
      AND full_spine.sales_qualified_source_name = bookings_by_day.sales_qualified_source_name
  GROUP BY ALL

)

SELECT * FROM final