{{ simple_cte([
    ('dim_date','dim_date'),
    ('mart_sales_funnel_target_daily', 'mart_sales_funnel_target_daily'),
    ('mart_crm_opportunity_daily_snapshot', 'mart_crm_opportunity_daily_snapshot')
]) }},

pipeline_metrics_pack_scaffold AS (

    SELECT DISTINCT
      report_role_level_1                                                                                                AS role_level_1,
      report_role_level_2                                                                                                AS role_level_2,
      report_role_level_3                                                                                                AS role_level_3,
      report_geo_pubsec_segment,
      order_type_grouped,
      sales_qualified_source_name_simplified,                                                                                                  AS sales_qualified_source_name,
      pipeline_created_fiscal_quarter_name                                                                               AS fiscal_quarter_name,
      snapshot_date                                                                                                      AS date,
      DATEDIFF(quarter, pipeline_created_fiscal_quarter_date, dim_date.current_first_day_of_fiscal_quarter)              AS relative_quarter,
      pipeline_week_of_fiscal_quarter                                                                                    AS week_of_fiscal_quarter,
      dim_date.current_week_of_fiscal_quarter_normalised                                                                 AS current_week_of_fiscal_quarter_normalised,
      dim_date.day_of_fiscal_quarter_normalised                                                                          AS day_of_fiscal_quarter,
      dim_date.current_day_of_fiscal_quarter_normalised                                                                  AS current_day_of_fiscal_quarter_normalised
    FROM mart_crm_opportunity_daily_snapshot
    LEFT JOIN dim_date ON mart_crm_opportunity_daily_snapshot.pipeline_created_date = dim_date.date_actual
    WHERE snapshot_first_day_of_fiscal_quarter >= DATEADD('quarter', -6, current_first_day_of_fiscal_quarter)

    UNION

    SELECT DISTINCT
      crm_user_role_level_1                                                                                              AS role_level_1,
      crm_user_role_level_2                                                                                              AS role_level_2,
      crm_user_role_level_3                                                                                              AS role_level_3,
      CASE 
        WHEN crm_user_role_level_2 = 'AMER_PUBSEC' THEN 'AMER-PUBSEC' 
        ELSE crm_user_role_level_1 
      END                                                                                                                AS report_geo_pubsec_segment,
      order_type_grouped,
      sales_qualified_source_name,
      dim_date.fiscal_quarter_name_fy                                                                                    AS fiscal_quarter_name,
      dim_date.date_actual                                                                                               AS date,
      DATEDIFF(quarter, dim_date.first_day_of_fiscal_quarter, dim_date.current_first_day_of_fiscal_quarter)              AS relative_quarter,
      dim_date.week_of_fiscal_quarter_normalised                                                                         AS week_of_fiscal_quarter,
      dim_date.current_week_of_fiscal_quarter_normalised                                                                 AS current_week_of_fiscal_quarter_normalised,
      dim_date.day_of_fiscal_quarter_normalised                                                                          AS day_of_fiscal_quarter,
      dim_date.current_day_of_fiscal_quarter_normalised                                                                  AS current_day_of_fiscal_quarter_normalised
    FROM mart_sales_funnel_target_daily
    LEFT JOIN dim_date ON mart_sales_funnel_target_daily.target_date = dim_date.date_actual
    WHERE dim_date.fiscal_year = dim_date.current_fiscal_year

)

SELECT * FROM pipeline_metrics_pack_scaffold