{{ simple_cte([
    ('dim_date','dim_date'),
    ('targets', 'fct_sales_funnel_target')
]) }},


-- Single targets CTE with all necessary date information, expanded to daily grain because fct_sales_funnel_target only has monthly grain
targets_with_dates AS (
    SELECT
      -- Date info
      dim_date.date_actual                    AS target_date,
      dim_date.date_id                        AS target_date_id,
      dim_date.first_day_of_month             AS target_month_date,
      targets.target_month_id                 AS target_month_date_id,
      dim_date.fiscal_quarter_name_fy,
      dim_date.fiscal_year,
      dim_date.days_in_month_count,
      -- Dimensional information 
      targets.dim_crm_user_hierarchy_sk,
      targets.dim_sales_qualified_source_id,
      targets.dim_order_type_id,
      -- Target information
      targets.kpi_name,
      targets.allocated_target
    FROM dim_date
    INNER JOIN targets
      ON targets.target_month_id = dim_date.date_id
),

targets_daily AS (
  SELECT 
    target_date,
    target_date_id,
    fiscal_quarter_name_fy,
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- Create surrogate keys for joining in the final CTE
    {{ dbt_utils.generate_surrogate_key(['target_month_date_id', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}   AS month_join_key,
    {{ dbt_utils.generate_surrogate_key(['fiscal_quarter_name_fy', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS quarter_join_key,
    {{ dbt_utils.generate_surrogate_key(['fiscal_year', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}            AS year_join_key,

    -- KPI aggregation
    -- TBD how we want the daily targets to appear for each date grain. The targets table has a monthly grain, so do we want to see the grain only on the first day of the month?
    SUM(IFF(kpi_name = 'Deals', allocated_target / days_in_month_count , 0))                    AS deals_daily_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', allocated_target / days_in_month_count, 0))                 AS new_logos_daily_allocated_target,
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', allocated_target / days_in_month_count, 0))     AS saos_daily_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR', allocated_target / days_in_month_count, 0))                   AS net_arr_daily_allocated_target,
    SUM(IFF(kpi_name = 'ATR', allocated_target / days_in_month_count, 0))                       AS atr_daily_allocated_target,
    SUM(IFF(kpi_name = 'Partner Net ARR', allocated_target / days_in_month_count, 0))           AS partner_net_arr_daily_allocated_target,
    SUM(IFF(kpi_name = 'PS Value', allocated_target / days_in_month_count, 0))                  AS ps_value_daily_allocated_target,
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', allocated_target / days_in_month_count, 0)) AS ps_value_pipeline_created_daily_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', allocated_target / days_in_month_count, 0))  AS net_arr_pipeline_created_daily_allocated_target,
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', allocated_target / days_in_month_count, 0))  AS churn_contraction_amount_daily_allocated_target
  FROM targets_with_dates
  {{ dbt_utils.group_by(n=11) }}
),

targets_monthly AS (
  SELECT 
    target_month_date,
    target_month_date_id,
    fiscal_quarter_name_fy,
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- Create surrogate key for joining in the final CTE
    {{ dbt_utils.generate_surrogate_key(['target_month_date_id', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS month_join_key,
    -- KPI aggregation
    SUM(IFF(kpi_name = 'Deals', allocated_target, 0))                       AS deals_monthly_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', allocated_target, 0))                   AS new_logos_monthly_allocated_target,
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', allocated_target, 0))       AS saos_monthly_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR', allocated_target, 0))                     AS net_arr_monthly_allocated_target,
    SUM(IFF(kpi_name = 'ATR', allocated_target, 0))                         AS atr_monthly_allocated_target,
    SUM(IFF(kpi_name = 'Partner Net ARR', allocated_target, 0))             AS partner_net_arr_monthly_allocated_target,
    SUM(IFF(kpi_name = 'PS Value', allocated_target, 0))                    AS ps_value_monthly_allocated_target,
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', allocated_target, 0))   AS ps_value_pipeline_created_monthly_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', allocated_target, 0))    AS net_arr_pipeline_created_monthly_allocated_target,
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', allocated_target, 0))    AS churn_contraction_amount_monthly_allocated_target
  FROM targets_with_dates
  {{ dbt_utils.group_by(n=8) }}
),

-- Quarterly targets
targets_quarterly AS (
  SELECT 
    fiscal_quarter_name_fy,
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- Create surrogate key for joining in the final CTE
    {{ dbt_utils.generate_surrogate_key(['fiscal_quarter_name_fy', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS quarter_join_key,
    -- KPI aggregation
    SUM(IFF(kpi_name = 'Deals', allocated_target, 0))                     AS deals_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', allocated_target, 0))                 AS new_logos_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', allocated_target, 0))     AS saos_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR', allocated_target, 0))                   AS net_arr_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'ATR', allocated_target, 0))                       AS atr_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'Partner Net ARR', allocated_target, 0))           AS partner_net_arr_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'PS Value', allocated_target, 0))                  AS ps_value_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', allocated_target, 0)) AS ps_value_pipeline_created_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', allocated_target, 0))  AS net_arr_pipeline_created_quarterly_allocated_target,
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', allocated_target, 0))  AS churn_contraction_amount_quarterly_allocated_target
  FROM targets_with_dates
  {{ dbt_utils.group_by(n=6) }}
),

-- Yearly targets
targets_yearly AS (
  SELECT 
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- Create surrogate key for joining in the final CTE
    {{ dbt_utils.generate_surrogate_key(['fiscal_year', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS year_join_key,
    -- KPI aggregation
    SUM(IFF(kpi_name = 'Deals', allocated_target, 0))                     AS deals_yearly_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', allocated_target, 0))                 AS new_logos_yearly_allocated_target,
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', allocated_target, 0))     AS saos_yearly_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR', allocated_target, 0))                   AS net_arr_yearly_allocated_target,
    SUM(IFF(kpi_name = 'ATR', allocated_target, 0))                       AS atr_yearly_allocated_target,
    SUM(IFF(kpi_name = 'Partner Net ARR', allocated_target, 0))           AS partner_net_arr_yearly_allocated_target,
    SUM(IFF(kpi_name = 'PS Value', allocated_target, 0))                  AS ps_value_yearly_allocated_target,
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', allocated_target, 0)) AS ps_value_pipeline_created_yearly_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', allocated_target, 0))  AS net_arr_pipeline_created_yearly_allocated_target,
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', allocated_target, 0))  AS churn_contraction_amount_yearly_allocated_target
  FROM targets_with_dates
  {{ dbt_utils.group_by(n=5) }}
),

-- Join all the target date grains together 
final AS (
  SELECT
    targets_daily.target_date,
    targets_daily.fiscal_quarter_name_fy,
    targets_daily.fiscal_year,
    targets_daily.dim_crm_user_hierarchy_sk,
    targets_daily.dim_sales_qualified_source_id,
    targets_daily.dim_order_type_id,
    targets_daily.deals_daily_allocated_target,
    targets_daily.new_logos_daily_allocated_target,
    targets_daily.saos_daily_allocated_target,
    targets_daily.net_arr_daily_allocated_target,
    targets_daily.atr_daily_allocated_target,
    targets_daily.partner_net_arr_daily_allocated_target,
    targets_daily.ps_value_daily_allocated_target,
    targets_daily.ps_value_pipeline_created_daily_allocated_target,
    targets_daily.net_arr_pipeline_created_daily_allocated_target,
    targets_daily.churn_contraction_amount_daily_allocated_target,
    targets_monthly.target_month_date,
    targets_monthly.target_month_date_id,
    targets_monthly.deals_monthly_allocated_target,
    targets_monthly.new_logos_monthly_allocated_target,
    targets_monthly.saos_monthly_allocated_target,
    targets_monthly.net_arr_monthly_allocated_target,
    targets_monthly.atr_monthly_allocated_target,
    targets_monthly.partner_net_arr_monthly_allocated_target,
    targets_monthly.ps_value_monthly_allocated_target,
    targets_monthly.ps_value_pipeline_created_monthly_allocated_target,
    targets_monthly.net_arr_pipeline_created_monthly_allocated_target,
    targets_monthly.churn_contraction_amount_monthly_allocated_target,
    targets_quarterly.deals_quarterly_allocated_target,
    targets_quarterly.new_logos_quarterly_allocated_target,
    targets_quarterly.saos_quarterly_allocated_target,
    targets_quarterly.net_arr_quarterly_allocated_target,
    targets_quarterly.atr_quarterly_allocated_target,
    targets_quarterly.partner_net_arr_quarterly_allocated_target,
    targets_quarterly.ps_value_quarterly_allocated_target,
    targets_quarterly.ps_value_pipeline_created_quarterly_allocated_target,
    targets_quarterly.net_arr_pipeline_created_quarterly_allocated_target,
    targets_quarterly.churn_contraction_amount_quarterly_allocated_target,
    targets_yearly.deals_yearly_allocated_target,
    targets_yearly.new_logos_yearly_allocated_target,
    targets_yearly.saos_yearly_allocated_target,
    targets_yearly.net_arr_yearly_allocated_target,
    targets_yearly.atr_yearly_allocated_target,
    targets_yearly.partner_net_arr_yearly_allocated_target,
    targets_yearly.ps_value_yearly_allocated_target,
    targets_yearly.ps_value_pipeline_created_yearly_allocated_target,
    targets_yearly.net_arr_pipeline_created_yearly_allocated_target,
    targets_yearly.churn_contraction_amount_yearly_allocated_target
  FROM targets_daily
  LEFT JOIN targets_monthly
    ON targets_daily.month_join_key = targets_monthly.month_join_key
  LEFT JOIN targets_quarterly
    ON targets_daily.quarter_join_key = targets_quarterly.quarter_join_key
  LEFT JOIN targets_yearly
    ON targets_daily.year_join_key = targets_yearly.year_join_key
)

SELECT * 
FROM final