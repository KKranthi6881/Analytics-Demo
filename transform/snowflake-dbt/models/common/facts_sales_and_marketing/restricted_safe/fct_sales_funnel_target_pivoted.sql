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
  FROM (
    SELECT
      target_month_date,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      allocated_target
    FROM targets_with_dates
  )
  PIVOT (
    MAX(allocated_target) -- the underlying table is already at a monthly grain so we just capture that
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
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
  FROM (
    SELECT
      fiscal_quarter_name_fy,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      allocated_target
    FROM targets_with_dates
    WHERE target_date = first_day_of_month  -- Only include one day per month
  )
  PIVOT (
    SUM(allocated_target)
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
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
  FROM (
    SELECT
      fiscal_year,
      dim_crm_user_hierarchy_sk,
      dim_sales_qualified_source_id,
      dim_order_type_id,
      kpi_name,
      allocated_target
    FROM targets_with_dates
    WHERE target_date = first_day_of_month  -- Only include one day per month
  )
  PIVOT (
    SUM(allocated_target)
    FOR kpi_name IN ('Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR', 'ATR', 
                     'Partner Net ARR', 'PS Value', 'PS Value Pipeline Created', 
                     'Net ARR Pipeline Created', 'Churn/Contraction Amount')
  )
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
  FROM (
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
  )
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
    pivoted_daily_targets.target_date,
    pivoted_daily_targets.target_month_date,
    pivoted_daily_targets.fiscal_quarter_name_fy,
    pivoted_daily_targets.fiscal_year,
    pivoted_daily_targets.dim_crm_user_hierarchy_sk,
    pivoted_daily_targets.dim_sales_qualified_source_id,
    pivoted_daily_targets.dim_order_type_id,
    
    -- Deals KPI
    pivoted_daily_targets.deals_daily_allocated_target,
    pivoted_targets_monthly.deals_allocated_target AS deals_monthly_allocated_target,
    pivoted_targets_quarterly.deals_allocated_target AS deals_quarterly_allocated_target,
    pivoted_targets_yearly.deals_allocated_target AS deals_yearly_allocated_target,
    targets_to_date.deals_month_to_date_allocated_target,
    targets_to_date.deals_quarter_to_date_allocated_target,
    targets_to_date.deals_year_to_date_allocated_target,
    
    -- New Logos KPI
    pivoted_daily_targets.new_logos_daily_allocated_target,
    pivoted_targets_monthly.new_logos_allocated_target AS new_logos_monthly_allocated_target,
    pivoted_targets_quarterly.new_logos_allocated_target AS new_logos_quarterly_allocated_target,
    pivoted_targets_yearly.new_logos_allocated_target AS new_logos_yearly_allocated_target,
    targets_to_date.new_logos_month_to_date_allocated_target,
    targets_to_date.new_logos_quarter_to_date_allocated_target,
    targets_to_date.new_logos_year_to_date_allocated_target,
    
    -- Stage 1 Opportunities KPI
    pivoted_daily_targets.saos_daily_allocated_target,
    pivoted_targets_monthly.saos_allocated_target AS saos_monthly_allocated_target,
    pivoted_targets_quarterly.saos_allocated_target AS saos_quarterly_allocated_target,
    pivoted_targets_yearly.saos_allocated_target AS saos_yearly_allocated_target,
    targets_to_date.saos_month_to_date_allocated_target,
    targets_to_date.saos_quarter_to_date_allocated_target,
    targets_to_date.saos_year_to_date_allocated_target,
    
    -- Net ARR KPI
    pivoted_daily_targets.net_arr_daily_allocated_target,
    pivoted_targets_monthly.net_arr_allocated_target AS net_arr_monthly_allocated_target,
    pivoted_targets_quarterly.net_arr_allocated_target AS net_arr_quarterly_allocated_target,
    pivoted_targets_yearly.net_arr_allocated_target AS net_arr_yearly_allocated_target,
    targets_to_date.net_arr_month_to_date_allocated_target,
    targets_to_date.net_arr_quarter_to_date_allocated_target,
    targets_to_date.net_arr_year_to_date_allocated_target,
    
    -- ATR KPI
    pivoted_daily_targets.atr_daily_allocated_target,
    pivoted_targets_monthly.atr_allocated_target AS atr_monthly_allocated_target,
    pivoted_targets_quarterly.atr_allocated_target AS atr_quarterly_allocated_target,
    pivoted_targets_yearly.atr_allocated_target AS atr_yearly_allocated_target,
    targets_to_date.atr_month_to_date_allocated_target,
    targets_to_date.atr_quarter_to_date_allocated_target,
    targets_to_date.atr_year_to_date_allocated_target,
    
    -- Partner Net ARR KPI
    pivoted_daily_targets.partner_net_arr_daily_allocated_target,
    pivoted_targets_monthly.partner_net_arr_allocated_target AS partner_net_arr_monthly_allocated_target,
    pivoted_targets_quarterly.partner_net_arr_allocated_target AS partner_net_arr_quarterly_allocated_target,
    pivoted_targets_yearly.partner_net_arr_allocated_target AS partner_net_arr_yearly_allocated_target,
    targets_to_date.partner_net_arr_month_to_date_allocated_target,
    targets_to_date.partner_net_arr_quarter_to_date_allocated_target,
    targets_to_date.partner_net_arr_year_to_date_allocated_target,
    
    -- PS Value KPI
    pivoted_daily_targets.ps_value_daily_allocated_target,
    pivoted_targets_monthly.ps_value_allocated_target AS ps_value_monthly_allocated_target,
    pivoted_targets_quarterly.ps_value_allocated_target AS ps_value_quarterly_allocated_target,
    pivoted_targets_yearly.ps_value_allocated_target AS ps_value_yearly_allocated_target,
    targets_to_date.ps_value_month_to_date_allocated_target,
    targets_to_date.ps_value_quarter_to_date_allocated_target,
    targets_to_date.ps_value_year_to_date_allocated_target,
    
    -- PS Value Pipeline Created KPI
    pivoted_daily_targets.ps_value_pipeline_created_daily_allocated_target,
    pivoted_targets_monthly.ps_value_pipeline_created_allocated_target AS ps_value_pipeline_created_monthly_allocated_target,
    pivoted_targets_quarterly.ps_value_pipeline_created_allocated_target AS ps_value_pipeline_created_quarterly_allocated_target,
    pivoted_targets_yearly.ps_value_pipeline_created_allocated_target AS ps_value_pipeline_created_yearly_allocated_target,
    targets_to_date.ps_value_pipeline_created_month_to_date_allocated_target,
    targets_to_date.ps_value_pipeline_created_quarter_to_date_allocated_target,
    targets_to_date.ps_value_pipeline_created_year_to_date_allocated_target,
    
    -- Net ARR Pipeline Created KPI
    pivoted_daily_targets.net_arr_pipeline_created_daily_allocated_target,
    pivoted_targets_monthly.net_arr_pipeline_created_allocated_target AS net_arr_pipeline_created_monthly_allocated_target,
    pivoted_targets_quarterly.net_arr_pipeline_created_allocated_target AS net_arr_pipeline_created_quarterly_allocated_target,
    pivoted_targets_yearly.net_arr_pipeline_created_allocated_target AS net_arr_pipeline_created_yearly_allocated_target,
    targets_to_date.net_arr_pipeline_created_month_to_date_allocated_target,
    targets_to_date.net_arr_pipeline_created_quarter_to_date_allocated_target,
    targets_to_date.net_arr_pipeline_created_year_to_date_allocated_target,
    
    -- Churn/Contraction Amount KPI
    pivoted_daily_targets.churn_contraction_amount_daily_allocated_target,
    pivoted_targets_monthly.churn_contraction_amount_allocated_target AS churn_contraction_amount_monthly_allocated_target,
    pivoted_targets_quarterly.churn_contraction_amount_allocated_target AS churn_contraction_amount_quarterly_allocated_target,
    pivoted_targets_yearly.churn_contraction_amount_allocated_target AS churn_contraction_amount_yearly_allocated_target,
    targets_to_date.churn_contraction_amount_month_to_date_allocated_target,
    targets_to_date.churn_contraction_amount_quarter_to_date_allocated_target,
    targets_to_date.churn_contraction_amount_year_to_date_allocated_target
  
  FROM pivoted_daily_targets
  LEFT JOIN pivoted_targets_monthly
    ON pivoted_daily_targets.target_month_date = pivoted_targets_monthly.target_month_date
    AND pivoted_daily_targets.dim_crm_user_hierarchy_sk = pivoted_targets_monthly.dim_crm_user_hierarchy_sk
    AND pivoted_daily_targets.dim_sales_qualified_source_id = pivoted_targets_monthly.dim_sales_qualified_source_id
    AND pivoted_daily_targets.dim_order_type_id = pivoted_targets_monthly.dim_order_type_id
  
  LEFT JOIN pivoted_targets_quarterly
    ON pivoted_daily_targets.fiscal_quarter_name_fy = pivoted_targets_quarterly.fiscal_quarter_name_fy
    AND pivoted_daily_targets.dim_crm_user_hierarchy_sk = pivoted_targets_quarterly.dim_crm_user_hierarchy_sk
    AND pivoted_daily_targets.dim_sales_qualified_source_id = pivoted_targets_quarterly.dim_sales_qualified_source_id
    AND pivoted_daily_targets.dim_order_type_id = pivoted_targets_quarterly.dim_order_type_id
  
  LEFT JOIN pivoted_targets_yearly
    ON pivoted_daily_targets.fiscal_year = pivoted_targets_yearly.fiscal_year
    AND pivoted_daily_targets.dim_crm_user_hierarchy_sk = pivoted_targets_yearly.dim_crm_user_hierarchy_sk
    AND pivoted_daily_targets.dim_sales_qualified_source_id = pivoted_targets_yearly.dim_sales_qualified_source_id
    AND pivoted_daily_targets.dim_order_type_id = pivoted_targets_yearly.dim_order_type_id
  
  LEFT JOIN targets_to_date
    ON pivoted_daily_targets.target_date = targets_to_date.target_date
    AND pivoted_daily_targets.dim_crm_user_hierarchy_sk = targets_to_date.dim_crm_user_hierarchy_sk
    AND pivoted_daily_targets.dim_sales_qualified_source_id = targets_to_date.dim_sales_qualified_source_id
    AND pivoted_daily_targets.dim_order_type_id = targets_to_date.dim_order_type_id
)

SELECT * 
FROM final
where dim_crm_user_hierarchy_sk = 'ASM_PUBSEC_FSI-2025'
and dim_sales_qualified_source_id = 'c5f4d5d4463ad147a856752010897c43'
and dim_order_type_id = 'afc8fe87cec7435c0e7d6098d6ed1bb1'
and FISCAL_QUARTER_NAME_FY = 'FY25-Q2'