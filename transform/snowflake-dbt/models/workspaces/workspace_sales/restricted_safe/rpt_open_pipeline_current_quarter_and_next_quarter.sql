{{ simple_cte([
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('dim_date', 'dim_date'),
]) }},

open_pipeline_metrics AS (

  SELECT
    CASE 
      WHEN days_in_stage <= 50 THEN '<= 50 days'
      WHEN days_in_stage <= 90 THEN '51-90 days'
      WHEN days_in_stage <= 180 THEN '91-180 days'
      WHEN days_in_stage > 180 THEN '>= 180 days'
    END                                                                                                            AS days_in_stage_bucket,
    CASE
    WHEN days_in_stage <= 90 
      AND CURRENT_DATE() - sales_last_activity_date <= 30
        THEN 'Healthy Pipeline'
    WHEN days_in_stage > 90 
      AND CURRENT_DATE() - sales_last_activity_date > 30
        THEN 'Stale'
    WHEN days_in_stage > 90
        THEN 'Stalled'
    END                                                                                                            AS pipeline_health_bucket,
    report_role_level_1,
    report_role_level_2,
    report_role_level_3,
    report_geo_pubsec_segment,
    forecast_category_name,
    sales_qualified_source_name,
    IFF(mart_crm_opportunity.close_fiscal_quarter_date = dim_date.current_first_day_of_fiscal_quarter, 'CQ', 'NQ') AS quarter_name_cq_or_nq,
    SUM(net_arr)                                                                                                   AS open_pipeline_net_arr,
    SUM(calculated_deal_count)                                                                                     AS open_deal_count 

  FROM mart_crm_opportunity
  LEFT JOIN dim_date
    ON mart_crm_opportunity.close_date = dim_date.date_actual
  WHERE 
    mart_crm_opportunity.is_eligible_open_pipeline = TRUE
    AND mart_crm_opportunity.close_fiscal_quarter_date BETWEEN dim_date.current_first_day_of_fiscal_quarter AND DATEADD('quarter', 1, dim_date.current_first_day_of_fiscal_quarter)
  GROUP BY ALL

)

SELECT * FROM open_pipeline_metrics