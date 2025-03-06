{{ simple_cte([
    ('dim_date','dim_date'),
    ('targets', 'fct_sales_funnel_target')
]) }},

-- 7.3 seconds for pivot
-- 10.1 seconds sum(iff)




-- Single targets CTE with all necessary date information, expanded to daily grain because fct_sales_funnel_target only has monthly grain
targets_with_dates AS (
    SELECT
      -- Date info
      dim_date.date_actual                    AS target_date,
      dim_date.date_id                        AS target_date_id,
      dim_date.first_day_of_month             AS target_month_date,
      targets.target_month_id,
      dim_date.first_day_of_month,   
      dim_date.fiscal_quarter_name_fy,
      dim_date.fiscal_year,

      -- Dimensional information 
      targets.dim_crm_user_hierarchy_sk,
      targets.dim_sales_qualified_source_id,
      targets.dim_order_type_id,
      -- Target information
      targets.kpi_name,
      targets.allocated_target,
      (targets.allocated_target / dim_date.days_in_month_count) AS daily_allocated_target -- used for targets "to date" i.e. what we should be on by a given date
    FROM targets   
    LEFT JOIN dim_date
      ON targets.first_day_of_month = dim_date.first_day_of_month
    
),



targets_daily AS (
  SELECT 
    target_date,
    target_month_date,
    fiscal_quarter_name_fy,
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- Create surrogate keys for joining in the final CTE
    {{ dbt_utils.generate_surrogate_key(['target_date_id', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}         AS day_join_key,
    {{ dbt_utils.generate_surrogate_key(['target_month_id', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}        AS month_join_key,
    {{ dbt_utils.generate_surrogate_key(['fiscal_quarter_name_fy', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS quarter_join_key,
    {{ dbt_utils.generate_surrogate_key(['fiscal_year', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}            AS year_join_key,

    -- KPI aggregation
    -- TBD how we want the daily targets to appear for each date grain. The targets table has a monthly grain, so do we want to see the grain only on the first day of the month?
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target , 0))                    AS deals_daily_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0))                 AS new_logos_daily_allocated_target,
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', daily_allocated_target, 0))     AS saos_daily_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR', daily_allocated_target, 0))                   AS net_arr_daily_allocated_target,
    SUM(IFF(kpi_name = 'ATR', daily_allocated_target, 0))                       AS atr_daily_allocated_target,
    SUM(IFF(kpi_name = 'Partner Net ARR', daily_allocated_target, 0))           AS partner_net_arr_daily_allocated_target,
    SUM(IFF(kpi_name = 'PS Value', daily_allocated_target, 0))                  AS ps_value_daily_allocated_target,
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', daily_allocated_target, 0)) AS ps_value_pipeline_created_daily_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', daily_allocated_target, 0))  AS net_arr_pipeline_created_daily_allocated_target,
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', daily_allocated_target, 0))  AS churn_contraction_amount_daily_allocated_target
  FROM targets_with_dates
  {{ dbt_utils.group_by(n=11) }}
),

targets_monthly AS (
  SELECT 
    target_month_date,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- Create surrogate key for joining in the final CTE
    {{ dbt_utils.generate_surrogate_key(['target_month_id', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}        AS month_join_key,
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
    WHERE target_date = first_day_of_month -- in this case we only want to sum targets at the start of each month
  {{ dbt_utils.group_by(n=5) }}
),

-- Quarterly targets
targets_quarterly AS (
  SELECT 
    fiscal_quarter_name_fy,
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
  WHERE target_date = first_day_of_month -- in this case we only want to sum targets at the start of each month
  {{ dbt_utils.group_by(n=5) }}
),

-- Yearly targets
targets_yearly AS (
  SELECT 
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- Create surrogate key for joining in the final CTE
    {{ dbt_utils.generate_surrogate_key(['fiscal_year', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}            AS year_join_key,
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
  WHERE target_date = first_day_of_month -- in this case we only want to sum targets at the start of each month
  {{ dbt_utils.group_by(n=5) }}
),

targets_to_date AS (

  SELECT DISTINCT -- duplicates appear owing to there being a row for each KPI in targets_with_dates
    {{ dbt_utils.generate_surrogate_key(['target_date_id', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }}         AS day_join_key,
    
    -- Targets to date: calculating how far we'd need to be by this date in order to meet the target for a given period
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS deals_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS deals_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS deals_year_to_date_allocated_target,

    -- New Logos to date targets
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS new_logos_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS new_logos_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS new_logos_year_to_date_allocated_target,

    -- Stage 1 Opportunities to date targets
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS saos_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS saos_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS saos_year_to_date_allocated_target,

    -- Net ARR to date targets
    SUM(IFF(kpi_name = 'Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS net_arr_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS net_arr_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS net_arr_year_to_date_allocated_target,

    -- ATR
    SUM(IFF(kpi_name = 'ATR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS atr_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'ATR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS atr_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'ATR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS atr_year_to_date_allocated_target,

    -- Partner Net ARR
    SUM(IFF(kpi_name = 'Partner Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS partner_net_arr_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Partner Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS partner_net_arr_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Partner Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS partner_net_arr_year_to_date_allocated_target,

    -- PS Value to date targets
    SUM(IFF(kpi_name = 'PS Value', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS ps_value_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'PS Value', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS ps_value_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'PS Value', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS ps_value_year_to_date_allocated_target,

    -- PS Value Pipeline Created to date targets
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS ps_value_pipeline_created_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS ps_value_pipeline_created_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS ps_value_pipeline_created_year_to_date_allocated_target,

    -- Net ARR Pipeline Created to date targets
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS net_arr_pipeline_created_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS net_arr_pipeline_created_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS net_arr_pipeline_created_year_to_date_allocated_target,

    -- Churn/Contraction Amount to date targets
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS churn_contraction_amount_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS churn_contraction_amount_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', daily_allocated_target, 0)) 
      OVER(PARTITION BY dim_crm_user_hierarchy_sk, dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS churn_contraction_amount_year_to_date_allocated_target
    FROM targets_with_dates
),

-- Join all the target date grains together 
final AS (
  SELECT  -- Still to figure out why we get duplicates
    -- Dates targets
    targets_daily.target_date,
    targets_daily.target_month_date,
    targets_daily.fiscal_quarter_name_fy,
    targets_daily.fiscal_year,

    -- IDs
    targets_daily.dim_crm_user_hierarchy_sk,
    targets_daily.dim_sales_qualified_source_id,
    targets_daily.dim_order_type_id,

    -- Daily targets
    targets_daily.deals_daily_allocated_target,
    targets_daily.new_logos_daily_allocated_target,
    targets_daily.saos_daily_allocated_target,
    targets_daily.net_arr_daily_allocated_target,
    targets_daily.atr_daily_allocated_target,
    targets_daily.partner_net_arr_daily_allocated_target,
    targets_daily.ps_value_daily_allocated_target,
    targets_daily.ps_value_pipeline_created_daily_allocated_target,
    targets_daily.net_arr_pipeline_created_daily_allocated_target,
    
    -- Monthly targets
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

    -- Quarterly targets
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

    -- Yearly targets
    targets_yearly.deals_yearly_allocated_target,
    targets_yearly.new_logos_yearly_allocated_target,
    targets_yearly.saos_yearly_allocated_target,
    targets_yearly.net_arr_yearly_allocated_target,
    targets_yearly.atr_yearly_allocated_target,
    targets_yearly.partner_net_arr_yearly_allocated_target,
    targets_yearly.ps_value_yearly_allocated_target,
    targets_yearly.ps_value_pipeline_created_yearly_allocated_target,
    targets_yearly.net_arr_pipeline_created_yearly_allocated_target,
    targets_yearly.churn_contraction_amount_yearly_allocated_target,

    -- Targets to date (by where we'd need to be on a given date to meet targets)
    targets_to_date.deals_month_to_date_allocated_target,
    targets_to_date.deals_quarter_to_date_allocated_target,
    targets_to_date.deals_year_to_date_allocated_target,

    -- New Logos to date
    targets_to_date.new_logos_month_to_date_allocated_target,
    targets_to_date.new_logos_quarter_to_date_allocated_target,
    targets_to_date.new_logos_year_to_date_allocated_target,

    -- Stage 1 Opportunities to date
    targets_to_date.saos_month_to_date_allocated_target,
    targets_to_date.saos_quarter_to_date_allocated_target,
    targets_to_date.saos_year_to_date_allocated_target,

    -- Net ARR to date
    targets_to_date.net_arr_month_to_date_allocated_target,
    targets_to_date.net_arr_quarter_to_date_allocated_target,
    targets_to_date.net_arr_year_to_date_allocated_target,

    -- ATR to date
    targets_to_date.atr_month_to_date_allocated_target,
    targets_to_date.atr_quarter_to_date_allocated_target,
    targets_to_date.atr_year_to_date_allocated_target,

    -- Partner Net ARR to date
    targets_to_date.partner_net_arr_month_to_date_allocated_target,
    targets_to_date.partner_net_arr_quarter_to_date_allocated_target,
    targets_to_date.partner_net_arr_year_to_date_allocated_target,

    -- PS Value to date
    targets_to_date.ps_value_month_to_date_allocated_target,
    targets_to_date.ps_value_quarter_to_date_allocated_target,
    targets_to_date.ps_value_year_to_date_allocated_target,

    -- PS Value Pipeline Created to date
    targets_to_date.ps_value_pipeline_created_month_to_date_allocated_target,
    targets_to_date.ps_value_pipeline_created_quarter_to_date_allocated_target,
    targets_to_date.ps_value_pipeline_created_year_to_date_allocated_target,

    -- Net ARR Pipeline Created to date
    targets_to_date.net_arr_pipeline_created_month_to_date_allocated_target,
    targets_to_date.net_arr_pipeline_created_quarter_to_date_allocated_target,
    targets_to_date.net_arr_pipeline_created_year_to_date_allocated_target,

    -- Churn/Contraction Amount to date
    targets_to_date.churn_contraction_amount_month_to_date_allocated_target,
    targets_to_date.churn_contraction_amount_quarter_to_date_allocated_target,
    targets_to_date.churn_contraction_amount_year_to_date_allocated_target
  FROM targets_daily
  LEFT JOIN targets_monthly
    ON targets_daily.month_join_key = targets_monthly.month_join_key
  LEFT JOIN targets_quarterly
    ON targets_daily.quarter_join_key = targets_quarterly.quarter_join_key
  LEFT JOIN targets_yearly
    ON targets_daily.year_join_key = targets_yearly.year_join_key
  LEFT JOIN targets_to_date
    ON targets_daily.day_join_key = targets_to_date.day_join_key

)

SELECT * 
FROM final
where dim_crm_user_hierarchy_sk = 'ENTG-APAC-APACCOM-APACCOM-SMB-2024'
and dim_sales_qualified_source_id = 'fece3146e515e7d76f3b5e4aea101f06'
and dim_order_type_id = 'afc8fe87cec7435c0e7d6098d6ed1bb1'
and target_date = '2023-04-01'


{# 
-- Create a derived table for monthly pivot
monthly_data AS (
    SELECT 
      target_month_date,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      allocated_target
    FROM targets_with_dates
    WHERE target_date = first_day_of_month
),

pivoted_targets_monthly AS (
  SELECT
    target_month_date,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    "'Deals'" AS deals_allocated_target,
    "'New Logos'" AS new_logos_allocated_target,
    "'Stage 1 Opportunities'" AS saos_allocated_target,
    "'Net ARR'" AS net_arr_allocated_target,
    "'ATR'" AS atr_allocated_target,
    "'Partner Net ARR'" AS partner_net_arr_allocated_target,
    "'PS Value'" AS ps_value_allocated_target,
    "'PS Value Pipeline Created'" AS ps_value_pipeline_created_allocated_target,
    "'Net ARR Pipeline Created'" AS net_arr_pipeline_created_allocated_target,
    "'Churn/Contraction Amount'" AS churn_contraction_amount_allocated_target
  FROM monthly_data
  PIVOT (
    MAX(allocated_target)
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
),

-- Create a derived table for quarterly pivot
quarterly_data AS (
    SELECT 
      fiscal_quarter_name_fy,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      allocated_target
    FROM targets_with_dates
    WHERE target_date = first_day_of_month
),

pivoted_targets_quarterly AS (
  SELECT
    fiscal_quarter_name_fy,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    "'Deals'" AS deals_allocated_target,
    "'New Logos'" AS new_logos_allocated_target,
    "'Stage 1 Opportunities'" AS saos_allocated_target,
    "'Net ARR'" AS net_arr_allocated_target,
    "'ATR'" AS atr_allocated_target,
    "'Partner Net ARR'" AS partner_net_arr_allocated_target,
    "'PS Value'" AS ps_value_allocated_target,
    "'PS Value Pipeline Created'" AS ps_value_pipeline_created_allocated_target,
    "'Net ARR Pipeline Created'" AS net_arr_pipeline_created_allocated_target,
    "'Churn/Contraction Amount'" AS churn_contraction_amount_allocated_target
  FROM quarterly_data
  PIVOT (
    SUM(allocated_target)
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
),

-- Create a derived table for yearly pivot
yearly_data AS (
    SELECT 
      fiscal_year,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      allocated_target
    FROM targets_with_dates
    WHERE target_date = first_day_of_month
),

pivoted_targets_yearly AS (
  SELECT
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    "'Deals'" AS deals_allocated_target,
    "'New Logos'" AS new_logos_allocated_target,
    "'Stage 1 Opportunities'" AS saos_allocated_target,
    "'Net ARR'" AS net_arr_allocated_target,
    "'ATR'" AS atr_allocated_target,
    "'Partner Net ARR'" AS partner_net_arr_allocated_target,
    "'PS Value'" AS ps_value_allocated_target,
    "'PS Value Pipeline Created'" AS ps_value_pipeline_created_allocated_target,
    "'Net ARR Pipeline Created'" AS net_arr_pipeline_created_allocated_target,
    "'Churn/Contraction Amount'" AS churn_contraction_amount_allocated_target
  FROM yearly_data
  PIVOT (
    SUM(allocated_target)
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
),

-- Create a derived table for daily pivot
daily_data AS (
    SELECT
      target_date,
      target_month_date,
      fiscal_quarter_name_fy,
      fiscal_year,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      daily_allocated_target
    FROM targets_with_dates
),

pivoted_daily_targets AS (
  SELECT
    target_date,
    target_month_date,
    fiscal_quarter_name_fy,
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    "'Deals'" AS deals_daily_allocated_target,
    "'New Logos'" AS new_logos_daily_allocated_target,
    "'Stage 1 Opportunities'" AS saos_daily_allocated_target,
    "'Net ARR'" AS net_arr_daily_allocated_target,
    "'ATR'" AS atr_daily_allocated_target,
    "'Partner Net ARR'" AS partner_net_arr_daily_allocated_target,
    "'PS Value'" AS ps_value_daily_allocated_target,
    "'PS Value Pipeline Created'" AS ps_value_pipeline_created_daily_allocated_target,
    "'Net ARR Pipeline Created'" AS net_arr_pipeline_created_daily_allocated_target,
    "'Churn/Contraction Amount'" AS churn_contraction_amount_daily_allocated_target
  FROM daily_data
  PIVOT (
    MAX(daily_allocated_target)
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
),

targets_to_date AS (
  SELECT
    target_date,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    {{ dbt_utils.generate_surrogate_key(['target_date', 'dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS day_join_key,
    
    -- Deals to date
    SUM(deals_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS deals_month_to_date_allocated_target,
    SUM(deals_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS deals_quarter_to_date_allocated_target,
    SUM(deals_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS deals_year_to_date_allocated_target,
    
    -- New Logos to date
    SUM(new_logos_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS new_logos_month_to_date_allocated_target,
    SUM(new_logos_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS new_logos_quarter_to_date_allocated_target,
    SUM(new_logos_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS new_logos_year_to_date_allocated_target,
    
    -- Stage 1 Opportunities to date
    SUM(saos_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS saos_month_to_date_allocated_target,
    SUM(saos_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS saos_quarter_to_date_allocated_target,
    SUM(saos_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS saos_year_to_date_allocated_target,
    
    -- Net ARR to date
    SUM(net_arr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS net_arr_month_to_date_allocated_target,
    SUM(net_arr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS net_arr_quarter_to_date_allocated_target,
    SUM(net_arr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS net_arr_year_to_date_allocated_target,
    
    -- ATR to date
    SUM(atr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS atr_month_to_date_allocated_target,
    SUM(atr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS atr_quarter_to_date_allocated_target,
    SUM(atr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS atr_year_to_date_allocated_target,
    
    -- Partner Net ARR to date
    SUM(partner_net_arr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS partner_net_arr_month_to_date_allocated_target,
    SUM(partner_net_arr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS partner_net_arr_quarter_to_date_allocated_target,
    SUM(partner_net_arr_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS partner_net_arr_year_to_date_allocated_target,
    
    -- PS Value to date
    SUM(ps_value_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS ps_value_month_to_date_allocated_target,
    SUM(ps_value_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS ps_value_quarter_to_date_allocated_target,
    SUM(ps_value_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS ps_value_year_to_date_allocated_target,
    
    -- PS Value Pipeline Created to date
    SUM(ps_value_pipeline_created_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS ps_value_pipeline_created_month_to_date_allocated_target,
    SUM(ps_value_pipeline_created_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS ps_value_pipeline_created_quarter_to_date_allocated_target,
    SUM(ps_value_pipeline_created_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS ps_value_pipeline_created_year_to_date_allocated_target,
    
    -- Net ARR Pipeline Created to date
    SUM(net_arr_pipeline_created_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS net_arr_pipeline_created_month_to_date_allocated_target,
    SUM(net_arr_pipeline_created_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS net_arr_pipeline_created_quarter_to_date_allocated_target,
    SUM(net_arr_pipeline_created_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS net_arr_pipeline_created_year_to_date_allocated_target,
    
    -- Churn/Contraction Amount to date
    SUM(churn_contraction_amount_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, target_month_date ORDER BY target_date)      AS churn_contraction_amount_month_to_date_allocated_target,
    SUM(churn_contraction_amount_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_quarter_name_fy ORDER BY target_date) AS churn_contraction_amount_quarter_to_date_allocated_target,
    SUM(churn_contraction_amount_daily_allocated_target) OVER(PARTITION BY dim_crm_user_hierarchy_sk, 
        dim_order_type_id, dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)            AS churn_contraction_amount_year_to_date_allocated_target
  FROM pivoted_daily_targets
),

final AS (
  SELECT
    -- Dimension columns
    pdt.target_date,
    pdt.target_month_date,
    pdt.fiscal_quarter_name_fy,
    pdt.fiscal_year,
    pdt.dim_crm_user_hierarchy_sk,
    pdt.dim_sales_qualified_source_id,
    pdt.dim_order_type_id,
    
    -- Deals KPI
    pdt.deals_daily_allocated_target,
    ptm.deals_allocated_target AS deals_monthly_allocated_target,
    ptq.deals_allocated_target AS deals_quarterly_allocated_target,
    pty.deals_allocated_target AS deals_yearly_allocated_target,
    ttd.deals_month_to_date_allocated_target,
    ttd.deals_quarter_to_date_allocated_target,
    ttd.deals_year_to_date_allocated_target,
    
    -- New Logos KPI
    pdt.new_logos_daily_allocated_target,
    ptm.new_logos_allocated_target AS new_logos_monthly_allocated_target,
    ptq.new_logos_allocated_target AS new_logos_quarterly_allocated_target,
    pty.new_logos_allocated_target AS new_logos_yearly_allocated_target,
    ttd.new_logos_month_to_date_allocated_target,
    ttd.new_logos_quarter_to_date_allocated_target,
    ttd.new_logos_year_to_date_allocated_target,
    
    -- Stage 1 Opportunities KPI
    pdt.saos_daily_allocated_target,
    ptm.saos_allocated_target AS saos_monthly_allocated_target,
    ptq.saos_allocated_target AS saos_quarterly_allocated_target,
    pty.saos_allocated_target AS saos_yearly_allocated_target,
    ttd.saos_month_to_date_allocated_target,
    ttd.saos_quarter_to_date_allocated_target,
    ttd.saos_year_to_date_allocated_target,
    
    -- Net ARR KPI
    pdt.net_arr_daily_allocated_target,
    ptm.net_arr_allocated_target AS net_arr_monthly_allocated_target,
    ptq.net_arr_allocated_target AS net_arr_quarterly_allocated_target,
    pty.net_arr_allocated_target AS net_arr_yearly_allocated_target,
    ttd.net_arr_month_to_date_allocated_target,
    ttd.net_arr_quarter_to_date_allocated_target,
    ttd.net_arr_year_to_date_allocated_target,
    
    -- ATR KPI
    pdt.atr_daily_allocated_target,
    ptm.atr_allocated_target AS atr_monthly_allocated_target,
    ptq.atr_allocated_target AS atr_quarterly_allocated_target,
    pty.atr_allocated_target AS atr_yearly_allocated_target,
    ttd.atr_month_to_date_allocated_target,
    ttd.atr_quarter_to_date_allocated_target,
    ttd.atr_year_to_date_allocated_target,
    
    -- Partner Net ARR KPI
    pdt.partner_net_arr_daily_allocated_target,
    ptm.partner_net_arr_allocated_target AS partner_net_arr_monthly_allocated_target,
    ptq.partner_net_arr_allocated_target AS partner_net_arr_quarterly_allocated_target,
    pty.partner_net_arr_allocated_target AS partner_net_arr_yearly_allocated_target,
    ttd.partner_net_arr_month_to_date_allocated_target,
    ttd.partner_net_arr_quarter_to_date_allocated_target,
    ttd.partner_net_arr_year_to_date_allocated_target,
    
    -- PS Value KPI
    pdt.ps_value_daily_allocated_target,
    ptm.ps_value_allocated_target AS ps_value_monthly_allocated_target,
    ptq.ps_value_allocated_target AS ps_value_quarterly_allocated_target,
    pty.ps_value_allocated_target AS ps_value_yearly_allocated_target,
    ttd.ps_value_month_to_date_allocated_target,
    ttd.ps_value_quarter_to_date_allocated_target,
    ttd.ps_value_year_to_date_allocated_target,
    
    -- PS Value Pipeline Created KPI
    pdt.ps_value_pipeline_created_daily_allocated_target,
    ptm.ps_value_pipeline_created_allocated_target AS ps_value_pipeline_created_monthly_allocated_target,
    ptq.ps_value_pipeline_created_allocated_target AS ps_value_pipeline_created_quarterly_allocated_target,
    pty.ps_value_pipeline_created_allocated_target AS ps_value_pipeline_created_yearly_allocated_target,
    ttd.ps_value_pipeline_created_month_to_date_allocated_target,
    ttd.ps_value_pipeline_created_quarter_to_date_allocated_target,
    ttd.ps_value_pipeline_created_year_to_date_allocated_target,
    
    -- Net ARR Pipeline Created KPI
    pdt.net_arr_pipeline_created_daily_allocated_target,
    ptm.net_arr_pipeline_created_allocated_target AS net_arr_pipeline_created_monthly_allocated_target,
    ptq.net_arr_pipeline_created_allocated_target AS net_arr_pipeline_created_quarterly_allocated_target,
    pty.net_arr_pipeline_created_allocated_target AS net_arr_pipeline_created_yearly_allocated_target,
    ttd.net_arr_pipeline_created_month_to_date_allocated_target,
    ttd.net_arr_pipeline_created_quarter_to_date_allocated_target,
    ttd.net_arr_pipeline_created_year_to_date_allocated_target,
    
    -- Churn/Contraction Amount KPI
    pdt.churn_contraction_amount_daily_allocated_target,
    ptm.churn_contraction_amount_allocated_target AS churn_contraction_amount_monthly_allocated_target,
    ptq.churn_contraction_amount_allocated_target AS churn_contraction_amount_quarterly_allocated_target,
    pty.churn_contraction_amount_allocated_target AS churn_contraction_amount_yearly_allocated_target,
    ttd.churn_contraction_amount_month_to_date_allocated_target,
    ttd.churn_contraction_amount_quarter_to_date_allocated_target,
    ttd.churn_contraction_amount_year_to_date_allocated_target
  
  FROM pivoted_daily_targets pdt
  LEFT JOIN pivoted_targets_monthly ptm
    ON pdt.target_month_date = ptm.target_month_date
    AND pdt.dim_crm_user_hierarchy_sk = ptm.dim_crm_user_hierarchy_sk
    AND pdt.dim_sales_qualified_source_id = ptm.dim_sales_qualified_source_id
    AND pdt.dim_order_type_id = ptm.dim_order_type_id
  
  LEFT JOIN pivoted_targets_quarterly ptq
    ON pdt.fiscal_quarter_name_fy = ptq.fiscal_quarter_name_fy
    AND pdt.dim_crm_user_hierarchy_sk = ptq.dim_crm_user_hierarchy_sk
    AND pdt.dim_sales_qualified_source_id = ptq.dim_sales_qualified_source_id
    AND pdt.dim_order_type_id = ptq.dim_order_type_id
  
  LEFT JOIN pivoted_targets_yearly pty
    ON pdt.fiscal_year = pty.fiscal_year
    AND pdt.dim_crm_user_hierarchy_sk = pty.dim_crm_user_hierarchy_sk
    AND pdt.dim_sales_qualified_source_id = pty.dim_sales_qualified_source_id
    AND pdt.dim_order_type_id = pty.dim_order_type_id
  
  LEFT JOIN targets_to_date ttd
    ON pdt.target_date = ttd.target_date
    AND pdt.dim_crm_user_hierarchy_sk = ttd.dim_crm_user_hierarchy_sk
    AND pdt.dim_sales_qualified_source_id = ttd.dim_sales_qualified_source_id
    AND pdt.dim_order_type_id = ttd.dim_order_type_id
)

SELECT * 
FROM final
WHERE dim_crm_user_hierarchy_sk = 'ENTG-APAC-APACCOM-APACCOM-SMB-2024'
AND dim_sales_qualified_source_id = 'fece3146e515e7d76f3b5e4aea101f06'
AND dim_order_type_id = 'afc8fe87cec7435c0e7d6098d6ed1bb1'
AND target_date = '2023-04-01' #}










{# and target_month_date = '2023-04-01' #}
{# pivoted_targets AS (
  SELECT
    target_date,
    target_month_date,
    fiscal_quarter_name_fy,
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    "'Deals'" AS deals_allocated_target
    {# ,
    "New Logos" AS new_logos_allocated_target,
    "Stage 1 Opportunities" AS saos_allocated_target,
    "Net ARR" AS net_arr_allocated_target,
    "ATR" AS atr_allocated_target,
    "Partner Net ARR" AS partner_net_arr_allocated_target,
    "PS Value" AS ps_value_allocated_target,
    "PS Value Pipeline Created" AS ps_value_pipeline_created_allocated_target,
    "Net ARR Pipeline Created" AS net_arr_pipeline_created_allocated_target,
    "Churn/Contraction Amount" AS churn_contraction_amount_allocated_target #}
  FROM (
    SELECT
      target_date,
      target_date_id,
      target_month_date,
      target_month_id,
      first_day_of_month,
      fiscal_quarter_name_fy,
      fiscal_year,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      allocated_target
    FROM targets_with_dates
  )
  PIVOT (
    MAX(allocated_target)
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
), #}













































-- TO DO once testing complete
-- compare targets for each field in PROD for existing tables
-- remove DISTINCT if possible
-- check join keys

{# 

DEALS_DAILY_ALLOCATED_TARGET: 0.44022 ✓
DEALS_MONTHLY_ALLOCATED_TARGET: 13.2066 ✓
DEALS_QUARTERLY_ALLOCATED_TARGET: 39.6198 ✓
DEALS_YEARLY_ALLOCATED_TARGET: 159.2198 ✓
DEALS_MONTH_TO_DATE_ALLOCATED_TARGET: 0.44022 ✓
DEALS_QUARTER_TO_DATE_ALLOCATED_TARGET: 26.85342 ✓
DEALS_YEAR_TO_DATE_ALLOCATED_TARGET: 26.85342 ✓ #}




