{{ simple_cte([
    ('dim_date','dim_date'),
    ('targets', 'fct_sales_funnel_target_daily')
]) }},    
    
, targets_dates AS (

  SELECT DISTINCT
    targets.first_day_of_month as target_month_date,
    targets.target_month_id as target_date_id,
    targets.first_day_of_month AS report_target_date,
    dim_date.fiscal_quarter_name_fy,
    targets.fiscal_year,
    targets.dim_crm_user_hierarchy_sk,
    targets.dim_sales_qualified_source_id,
    targets.dim_order_type_id,
    targets.kpi_name,
    targets.allocated_target
  FROM targets
  LEFT JOIN dim_date
    ON targets.target_month_id = dim_date.date_id

),

pivoted_targets AS (

  SELECT
    target_month_date,
    target_date_id,
    report_target_date,
    fiscal_quarter_name_fy,
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    "'Deals'"                       AS deals_created_monthly_allocated_target,
    "'New Logos'"                   AS new_logos_created_monthly_allocated_target,
    "'Stage 1 Opportunities'"       AS saos_created_monthly_allocated_target,
    "'Net ARR'"                     AS net_arr_monthly_allocated_target,
    "'ATR'"                         AS atr_created_monthly_allocated_target,
    "'Partner Net ARR'"             AS partner_net_arr_monthly_allocated_target,
    "'PS Value'"                    AS ps_value_monthly_allocated_target,
    "'PS Value Pipeline Created'"   AS ps_value_pipeline_created_monthly_allocated_target,
    "'Net ARR Pipeline Created'"    AS net_arr_pipeline_created_monthly_allocated_target,
    "'Churn/Contraction Amount'"    AS churn_contraction_amount_monthly_allocated_target
  FROM (
    SELECT *
    FROM targets_dates
    PIVOT (
      SUM(allocated_target)
      FOR kpi_name IN ('Net ARR', 'Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR Pipeline Created', 'Partner Net ARR', 'PS Value Pipeline Created', 'PS Value', 'Churn/Contraction Amount', 'ATR')
    ) AS pvt
  )

)

{{ dbt_audit(
    cte_ref="finalt",
    created_by="@anelson",
    updated_by="@anelson",
    created_date="2025-2-16",
    updated_date="2025-2-17",
  ) }}