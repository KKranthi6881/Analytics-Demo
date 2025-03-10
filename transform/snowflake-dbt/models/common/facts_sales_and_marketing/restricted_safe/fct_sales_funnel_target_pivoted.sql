
{{ simple_cte([
    ('dim_date','dim_date'),
    ('targets', 'fct_sales_funnel_target')
]) }},

-- fct_sales_funnel_target only has monthly grain so in this CTE we join on dim_date to obtain a daily grain
targets_with_dates AS (
    SELECT
      -- Date info
      dim_date.date_actual                    AS target_date,
      dim_date.date_id                        AS target_date_id,
      dim_date.first_day_of_month             AS target_month_date,
      targets.target_month_id,
      dim_date.first_day_of_month,   
      dim_date.fiscal_quarter_name_fy,
      dim_date.last_day_of_fiscal_quarter,
      dim_date.fiscal_year,
      dim_date.last_day_of_fiscal_year,

      -- Dimensional information 
      targets.dim_crm_user_hierarchy_sk,
      targets.dim_sales_qualified_source_id,
      targets.dim_order_type_id,

      -- Surrogate key to simplify joining and aggregation later as these 3 dimensions get used together to set up targets
      {{ dbt_utils.generate_surrogate_key(['dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS target_category_sk,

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
    -- Dates
    target_date,
    target_date_id,
    target_month_date,
    target_month_id,
    first_day_of_month, 
    fiscal_quarter_name_fy,
    last_day_of_fiscal_quarter,
    fiscal_year,
    last_day_of_fiscal_year,

    -- Dimensions
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    target_category_sk,

    -- Aggregations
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
  {{ dbt_utils.group_by(n=13) }}
),


targets_dates_monthly AS (

  SELECT DISTINCT
    targets.first_day_of_month AS target_month_date,
    targets.target_month_id AS target_month_date_id,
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
    target_month_date_id,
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
    FROM targets_dates_monthly
    PIVOT (
      SUM(allocated_target)
      FOR kpi_name IN ('Net ARR', 'Deals', 'New Logos', 'Stage 1 Opportunities', 'Net ARR Pipeline Created', 'Partner Net ARR', 'PS Value Pipeline Created', 'PS Value', 'Churn/Contraction Amount', 'ATR')
    ) AS pvt
  )

),
pivoted_targets_quarter AS (

  SELECT
    fiscal_quarter_name_fy,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- need a date to join on for the fiscal quarter
    MIN(target_month_date_id)                                AS target_quarter_date_id,
    SUM(deals_created_monthly_allocated_target)              AS deals_quarterly_allocated_target,
    SUM(new_logos_created_monthly_allocated_target)          AS new_logos_quarterly_allocated_target,
    SUM(saos_created_monthly_allocated_target)               AS saos_quarterly_allocated_target,
    SUM(net_arr_monthly_allocated_target)                    AS net_arr_quarterly_allocated_target,
    SUM(atr_created_monthly_allocated_target)                AS atr_quarterly_allocated_target,
    SUM(partner_net_arr_monthly_allocated_target)            AS partner_net_arr_quarterly_allocated_target,
    SUM(ps_value_monthly_allocated_target)                   AS ps_value_quarterly_allocated_target,
    SUM(ps_value_pipeline_created_monthly_allocated_target)  AS ps_value_pipeline_created_quarterly_allocated_target,
    SUM(net_arr_pipeline_created_monthly_allocated_target)   AS net_arr_pipeline_created_quarterly_allocated_target,
    SUM(churn_contraction_amount_monthly_allocated_target)   AS churn_contraction_amount_quarterly_allocated_target
  FROM pivoted_targets
  GROUP BY 1, 2, 3, 4

),

pivoted_targets_year AS (

  SELECT
    fiscal_year,
    dim_crm_user_hierarchy_sk,
    dim_sales_qualified_source_id,
    dim_order_type_id,
    -- need a date to join on for the fiscal quarter
    MIN(target_month_date_id)                                AS target_year_date_id,
    SUM(deals_created_monthly_allocated_target)              AS deals_yearly_allocated_target,
    SUM(new_logos_created_monthly_allocated_target)          AS new_logos_yearly_allocated_target,
    SUM(saos_created_monthly_allocated_target)               AS saos_yearly_allocated_target,
    SUM(net_arr_monthly_allocated_target)                    AS net_arr_yearly_allocated_target,
    SUM(atr_created_monthly_allocated_target)                AS atr_yearly_allocated_target,
    SUM(partner_net_arr_monthly_allocated_target)            AS partner_net_arr_yearly_allocated_target,
    SUM(ps_value_monthly_allocated_target)                   AS ps_value_yearlyallocated_target,
    SUM(ps_value_pipeline_created_monthly_allocated_target)  AS ps_value_pipeline_created_yearly_allocated_target,
    SUM(net_arr_pipeline_created_monthly_allocated_target)   AS net_arr_pipeline_created_yearly_allocated_target,
    SUM(churn_contraction_amount_monthly_allocated_target)   AS churn_contraction_amount_yearly_allocated_target
  FROM pivoted_targets
  GROUP BY 1, 2, 3, 4

),


targets_to_date AS (

-- STILL WIP AS WE WANT TO TEST A SPECIFIC CASE

  SELECT DISTINCT -- duplicates appear owing to there being a row for each KPI in targets_with_dates so we need to obtain the distinct values
    target_date_id,
    target_category_sk,
    
    -- Targets to date: calculating how far we'd need to be by this date in order to meet the target for a given period
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS deals_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS deals_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS deals_year_to_date_allocated_target,

    -- New Logos to date targets
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS new_logos_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS new_logos_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS new_logos_year_to_date_allocated_target,

    FROM targets_with_dates
),

final AS (

SELECT
    targets_daily.target_date,
    targets_daily.first_day_of_month, 
    targets_daily.fiscal_quarter_name_fy,
    targets_daily.last_day_of_fiscal_quarter,
    targets_daily.last_day_of_fiscal_year,

    pivoted_targets.target_month_date,
    pivoted_targets.target_month_date_id,
    {# pivoted_targets.fiscal_quarter_name_fy, #}
    pivoted_targets.fiscal_year,
    pivoted_targets.dim_crm_user_hierarchy_sk,
    pivoted_targets.dim_sales_qualified_source_id,
    pivoted_targets.dim_order_type_id,

-- Deals Targets
targets_daily.deals_daily_allocated_target,
pivoted_targets.deals_created_monthly_allocated_target,
pivoted_targets_quarter.deals_quarterly_allocated_target,
pivoted_targets_year.deals_yearly_allocated_target,

-- New Logos Targets
  targets_daily.new_logos_daily_allocated_target,
  pivoted_targets.new_logos_created_monthly_allocated_target,
  pivoted_targets_quarter.new_logos_quarterly_allocated_target,
  pivoted_targets_year.new_logos_yearly_allocated_target,
  targets_to_date.new_logos_month_to_date_allocated_target,
  targets_to_date.new_logos_quarter_to_date_allocated_target,
  targets_to_date.new_logos_year_to_date_allocated_target, 

-- SAOs Targets
targets_daily.saos_daily_allocated_target,
pivoted_targets.saos_created_monthly_allocated_target,
pivoted_targets_quarter.saos_quarterly_allocated_target,
pivoted_targets_year.saos_yearly_allocated_target,

-- Net ARR Targets
targets_daily.net_arr_daily_allocated_target,
pivoted_targets.net_arr_monthly_allocated_target,
pivoted_targets_quarter.net_arr_quarterly_allocated_target,
pivoted_targets_year.net_arr_yearly_allocated_target,

-- ATR Targets
targets_daily.atr_daily_allocated_target,
pivoted_targets.atr_created_monthly_allocated_target,
pivoted_targets_quarter.atr_quarterly_allocated_target,
pivoted_targets_year.atr_yearly_allocated_target,

-- Partner Net ARR Targets
targets_daily.partner_net_arr_daily_allocated_target,
pivoted_targets.partner_net_arr_monthly_allocated_target,
pivoted_targets_quarter.partner_net_arr_quarterly_allocated_target,
pivoted_targets_year.partner_net_arr_yearly_allocated_target,

-- PS Value Targets
targets_daily.ps_value_daily_allocated_target,
pivoted_targets.ps_value_monthly_allocated_target,
pivoted_targets_quarter.ps_value_quarterly_allocated_target,
pivoted_targets_year.ps_value_yearlyallocated_target,

-- PS Value Pipeline Created Targets
targets_daily.ps_value_pipeline_created_daily_allocated_target,
pivoted_targets.ps_value_pipeline_created_monthly_allocated_target,
pivoted_targets_quarter.ps_value_pipeline_created_quarterly_allocated_target,
pivoted_targets_year.ps_value_pipeline_created_yearly_allocated_target,

-- Net ARR Pipeline Created Targets
targets_daily.net_arr_pipeline_created_daily_allocated_target,
pivoted_targets.net_arr_pipeline_created_monthly_allocated_target,
pivoted_targets_quarter.net_arr_pipeline_created_quarterly_allocated_target,
pivoted_targets_year.net_arr_pipeline_created_yearly_allocated_target,

-- Churn Contraction Amount Targets
targets_daily.churn_contraction_amount_daily_allocated_target,
pivoted_targets.churn_contraction_amount_monthly_allocated_target,
pivoted_targets_quarter.churn_contraction_amount_quarterly_allocated_target,
pivoted_targets_year.churn_contraction_amount_yearly_allocated_target
FROM targets_daily
LEFT JOIN pivoted_targets
ON targets_daily.target_month_date = pivoted_targets.target_month_date
AND targets_daily.dim_order_type_id = pivoted_targets.dim_order_type_id
AND targets_daily.dim_crm_user_hierarchy_sk = pivoted_targets.dim_crm_user_hierarchy_sk
AND targets_daily.dim_sales_qualified_source_id = pivoted_targets.dim_sales_qualified_source_id
LEFT JOIN pivoted_targets_quarter
ON pivoted_targets.dim_order_type_id = pivoted_targets_quarter.dim_order_type_id
AND pivoted_targets.dim_crm_user_hierarchy_sk = pivoted_targets_quarter.dim_crm_user_hierarchy_sk
AND pivoted_targets.dim_sales_qualified_source_id = pivoted_targets_quarter.dim_sales_qualified_source_id
AND pivoted_targets.fiscal_quarter_name_fy = pivoted_targets_quarter.fiscal_quarter_name_fy
LEFT JOIN pivoted_targets_year
ON pivoted_targets.dim_order_type_id = pivoted_targets_year.dim_order_type_id
AND pivoted_targets.dim_crm_user_hierarchy_sk = pivoted_targets_year.dim_crm_user_hierarchy_sk
AND pivoted_targets.dim_sales_qualified_source_id = pivoted_targets_year.dim_sales_qualified_source_id
AND pivoted_targets.fiscal_year = pivoted_targets_year.fiscal_year
LEFT JOIN targets_to_date
    ON targets_daily.target_date_id = targets_to_date.target_date_id
    AND targets_daily.target_category_sk = targets_to_date.target_category_sk

)
select sum(new_logos_quarterly_allocated_target)
from final
where fiscal_quarter_name_fy = 'FY24-Q1'
AND target_date = last_day_of_fiscal_quarter
{# SELECT * 
FROM final
where dim_crm_user_hierarchy_sk = 'ENTG-APAC-APACCOM-APACCOM-SMB-2024'
and dim_sales_qualified_source_id = 'fece3146e515e7d76f3b5e4aea101f06'
and dim_order_type_id = 'afc8fe87cec7435c0e7d6098d6ed1bb1'
and target_date = '2023-02-07' #}

{# SELECT sum(new_logos_quarterly_allocated_target)
FROM final
WHERE FISCAL_QUARTER_NAME_FY = 'FY25-Q2'
AND target_date = last_day_of_fiscal_quarter #}


{# SELECT sum(new_logos_yearly_allocated_target) 
{# select * #}
FROM final
WHERE fiscal_year = 2025
AND target_date = last_day_of_fiscal_year #}




{# select 
    new_logos_daily_allocated_target,
    mtd_new_logos_daily_allocated_target,
    qtd_new_logos_daily_allocated_target,
    ytd_new_logos_daily_allocated_target
from prod.restricted_safe_common_mart_sales.rpt_gtm_pivoted_targets
where target_date = '2023-02-07'
and dim_crm_user_hierarchy_sk = 'entg-apac-apaccom-apaccom-smb-2024'
and dim_sales_qualified_source_id = 'fece3146e515e7d76f3b5e4aea101f06'
and dim_order_type_id = 'afc8fe87cec7435c0e7d6098d6ed1bb1' #}





























{# 




-- Separate CTE required for monthly, quarterly and yearly aggregations so as to avoid overcounting
monthly_categories_distinct AS (
  SELECT DISTINCT
    targets.target_month_id,
    dim_date.fiscal_quarter_name_fy,
    dim_date.fiscal_year,
    {{ dbt_utils.generate_surrogate_key(['dim_crm_user_hierarchy_sk', 'dim_sales_qualified_source_id', 'dim_order_type_id']) }} AS target_category_sk,
    targets.kpi_name,
    targets.allocated_target,
    (targets.allocated_target / dim_date.days_in_month_count) AS daily_allocated_target
  FROM targets
  LEFT JOIN dim_date
  ON targets.first_day_of_month = dim_date.first_day_of_month 
),

-- In this CTE we only need to use MAX rather than SUM because monthly_categories_distinct is already at a date grain 
targets_monthly AS (
  SELECT 
    target_month_id,
    fiscal_quarter_name_fy,
    fiscal_year,
    target_category_sk,
    MAX(IFF(kpi_name = 'Deals', allocated_target, 0))                       AS deals_monthly_allocated_target,
    MAX(IFF(kpi_name = 'New Logos', allocated_target, 0))                   AS new_logos_monthly_allocated_target,
    MAX(IFF(kpi_name = 'Stage 1 Opportunities', allocated_target, 0))       AS saos_monthly_allocated_target,
    MAX(IFF(kpi_name = 'Net ARR', allocated_target, 0))                     AS net_arr_monthly_allocated_target,
    MAX(IFF(kpi_name = 'ATR', allocated_target, 0))                         AS atr_monthly_allocated_target,
    MAX(IFF(kpi_name = 'Partner Net ARR', allocated_target, 0))             AS partner_net_arr_monthly_allocated_target,
    MAX(IFF(kpi_name = 'PS Value', allocated_target, 0))                    AS ps_value_monthly_allocated_target,
    MAX(IFF(kpi_name = 'PS Value Pipeline Created', allocated_target, 0))   AS ps_value_pipeline_created_monthly_allocated_target,
    MAX(IFF(kpi_name = 'Net ARR Pipeline Created', allocated_target, 0))    AS net_arr_pipeline_created_monthly_allocated_target,
    MAX(IFF(kpi_name = 'Churn/Contraction Amount', allocated_target, 0))    AS churn_contraction_amount_monthly_allocated_target
  FROM monthly_categories_distinct
  {{ dbt_utils.group_by(n=4) }}
),

-- Quarterly targets
targets_quarterly AS (
  SELECT 
    fiscal_quarter_name_fy,
    fiscal_year,
    target_category_sk,
    SUM(deals_monthly_allocated_target)                     AS deals_quarterly_allocated_target,
    SUM(new_logos_monthly_allocated_target)                 AS new_logos_quarterly_allocated_target,
    SUM(saos_monthly_allocated_target)                      AS saos_quarterly_allocated_target,
    SUM(net_arr_monthly_allocated_target)                   AS net_arr_quarterly_allocated_target,
    SUM(atr_monthly_allocated_target)                       AS atr_quarterly_allocated_target,
    SUM(partner_net_arr_monthly_allocated_target)           AS partner_net_arr_quarterly_allocated_target,
    SUM(ps_value_monthly_allocated_target)                  AS ps_value_quarterly_allocated_target,
    SUM(ps_value_pipeline_created_monthly_allocated_target) AS ps_value_pipeline_created_quarterly_allocated_target,
    SUM(net_arr_pipeline_created_monthly_allocated_target)  AS net_arr_pipeline_created_quarterly_allocated_target,
    SUM(churn_contraction_amount_monthly_allocated_target)  AS churn_contraction_amount_quarterly_allocated_target
  FROM targets_monthly
  {{ dbt_utils.group_by(n=3) }}
),

-- Yearly targets
targets_yearly AS (
  SELECT 
    fiscal_year,
    target_category_sk,
    SUM(deals_quarterly_allocated_target)                     AS deals_yearly_allocated_target,
    SUM(new_logos_quarterly_allocated_target)                 AS new_logos_yearly_allocated_target,
    SUM(saos_quarterly_allocated_target)     AS saos_yearly_allocated_target,
    SUM(net_arr_quarterly_allocated_target)                   AS net_arr_yearly_allocated_target,
    SUM(atr_quarterly_allocated_target)                       AS atr_yearly_allocated_target,
    SUM(partner_net_arr_quarterly_allocated_target)           AS partner_net_arr_yearly_allocated_target,
    SUM(ps_value_quarterly_allocated_target)                  AS ps_value_yearly_allocated_target,
    SUM(net_arr_pipeline_created_quarterly_allocated_target) AS ps_value_pipeline_created_yearly_allocated_target,
    SUM(net_arr_pipeline_created_quarterly_allocated_target)  AS net_arr_pipeline_created_yearly_allocated_target,
    SUM(churn_contraction_amount_quarterly_allocated_target)  AS churn_contraction_amount_yearly_allocated_target
  FROM targets_quarterly
  {{ dbt_utils.group_by(n=2) }}
),

targets_to_date AS (

-- STILL WIP AS WE WANT TO TEST A SPECIFIC CASE

  SELECT DISTINCT -- duplicates appear owing to there being a row for each KPI in targets_with_dates so we need to obtain the distinct values
    target_date_id,
    target_category_sk,
    
    -- Targets to date: calculating how far we'd need to be by this date in order to meet the target for a given period
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS deals_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS deals_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Deals', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS deals_year_to_date_allocated_target,

    -- New Logos to date targets
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS new_logos_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS new_logos_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'New Logos', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS new_logos_year_to_date_allocated_target,

    -- Stage 1 Opportunities to date targets
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS saos_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS saos_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Stage 1 Opportunities', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS saos_year_to_date_allocated_target,

    -- Net ARR to date targets
    SUM(IFF(kpi_name = 'Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS net_arr_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS net_arr_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS net_arr_year_to_date_allocated_target,

    -- ATR to date targets
    SUM(IFF(kpi_name = 'ATR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS atr_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'ATR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS atr_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'ATR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS atr_year_to_date_allocated_target,

    -- Partner Net ARR to date targets
    SUM(IFF(kpi_name = 'Partner Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS partner_net_arr_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Partner Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS partner_net_arr_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Partner Net ARR', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS partner_net_arr_year_to_date_allocated_target,

    -- PS Value to date targets
    SUM(IFF(kpi_name = 'PS Value', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS ps_value_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'PS Value', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS ps_value_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'PS Value', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS ps_value_year_to_date_allocated_target,

    -- PS Value Pipeline Created to date targets
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS ps_value_pipeline_created_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS ps_value_pipeline_created_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'PS Value Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS ps_value_pipeline_created_year_to_date_allocated_target,

    -- Net ARR Pipeline Created to date targets
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS net_arr_pipeline_created_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS net_arr_pipeline_created_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Net ARR Pipeline Created', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS net_arr_pipeline_created_year_to_date_allocated_target,

    -- Churn/Contraction Amount to date targets
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, target_month_date ORDER BY target_date)      AS churn_contraction_amount_month_to_date_allocated_target, 
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_quarter_name_fy ORDER BY target_date) AS churn_contraction_amount_quarter_to_date_allocated_target,
    SUM(IFF(kpi_name = 'Churn/Contraction Amount', daily_allocated_target, 0)) 
      OVER(PARTITION BY target_category_sk, fiscal_year ORDER BY target_date)            AS churn_contraction_amount_year_to_date_allocated_target
    FROM targets_with_dates
),

final AS (
  SELECT  
    -- Dates 
    targets_daily.target_date,
    targets_daily.target_month_date,
    targets_daily.fiscal_quarter_name_fy,
    targets_daily.fiscal_year,

    -- IDs
    targets_daily.dim_crm_user_hierarchy_sk,
    targets_daily.dim_sales_qualified_source_id,
    targets_daily.dim_order_type_id,

    -- Deals 
    targets_daily.deals_daily_allocated_target,
    targets_monthly.deals_monthly_allocated_target,
    targets_quarterly.deals_quarterly_allocated_target,
    targets_yearly.deals_yearly_allocated_target,
    targets_to_date.deals_month_to_date_allocated_target,
    targets_to_date.deals_quarter_to_date_allocated_target,
    targets_to_date.deals_year_to_date_allocated_target,
    
    -- New Logos 
    targets_daily.new_logos_daily_allocated_target,
    targets_monthly.new_logos_monthly_allocated_target, 
    targets_quarterly.new_logos_quarterly_allocated_target,
    targets_yearly.new_logos_yearly_allocated_target, 
    targets_to_date.new_logos_month_to_date_allocated_target,
    targets_to_date.new_logos_quarter_to_date_allocated_target,
    targets_to_date.new_logos_year_to_date_allocated_target, 
    
    -- Stage 1 Opportunities (SAOs) 
    targets_daily.saos_daily_allocated_target,
    targets_monthly.saos_monthly_allocated_target,
    targets_quarterly.saos_quarterly_allocated_target,
    targets_yearly.saos_yearly_allocated_target,
    targets_to_date.saos_month_to_date_allocated_target,
    targets_to_date.saos_quarter_to_date_allocated_target,
    targets_to_date.saos_year_to_date_allocated_target,
    
    -- Net ARR 
    targets_daily.net_arr_daily_allocated_target,
    targets_monthly.net_arr_monthly_allocated_target,
    targets_quarterly.net_arr_quarterly_allocated_target,
    targets_yearly.net_arr_yearly_allocated_target,
    targets_to_date.net_arr_month_to_date_allocated_target,
    targets_to_date.net_arr_quarter_to_date_allocated_target,
    targets_to_date.net_arr_year_to_date_allocated_target,
    
    -- ATR 
    targets_daily.atr_daily_allocated_target,
    targets_monthly.atr_monthly_allocated_target,
    targets_quarterly.atr_quarterly_allocated_target,
    targets_yearly.atr_yearly_allocated_target,
    targets_to_date.atr_month_to_date_allocated_target,
    targets_to_date.atr_quarter_to_date_allocated_target,
    targets_to_date.atr_year_to_date_allocated_target,
    
    -- Partner Net ARR 
    targets_daily.partner_net_arr_daily_allocated_target,
    targets_monthly.partner_net_arr_monthly_allocated_target,
    targets_quarterly.partner_net_arr_quarterly_allocated_target,
    targets_yearly.partner_net_arr_yearly_allocated_target,
    targets_to_date.partner_net_arr_month_to_date_allocated_target,
    targets_to_date.partner_net_arr_quarter_to_date_allocated_target,
    targets_to_date.partner_net_arr_year_to_date_allocated_target,
    
    -- PS Value 
    targets_daily.ps_value_daily_allocated_target,
    targets_monthly.ps_value_monthly_allocated_target,
    targets_quarterly.ps_value_quarterly_allocated_target,
    targets_yearly.ps_value_yearly_allocated_target,
    targets_to_date.ps_value_month_to_date_allocated_target,
    targets_to_date.ps_value_quarter_to_date_allocated_target,
    targets_to_date.ps_value_year_to_date_allocated_target,
    
    -- PS Value Pipeline Created 
    targets_daily.ps_value_pipeline_created_daily_allocated_target,
    targets_monthly.ps_value_pipeline_created_monthly_allocated_target,
    targets_quarterly.ps_value_pipeline_created_quarterly_allocated_target,
    targets_yearly.ps_value_pipeline_created_yearly_allocated_target,
    targets_to_date.ps_value_pipeline_created_month_to_date_allocated_target,
    targets_to_date.ps_value_pipeline_created_quarter_to_date_allocated_target,
    targets_to_date.ps_value_pipeline_created_year_to_date_allocated_target,
    
    -- Net ARR Pipeline Created 
    targets_daily.net_arr_pipeline_created_daily_allocated_target,
    targets_monthly.net_arr_pipeline_created_monthly_allocated_target,
    targets_quarterly.net_arr_pipeline_created_quarterly_allocated_target,
    targets_yearly.net_arr_pipeline_created_yearly_allocated_target,
    targets_to_date.net_arr_pipeline_created_month_to_date_allocated_target,
    targets_to_date.net_arr_pipeline_created_quarter_to_date_allocated_target,
    targets_to_date.net_arr_pipeline_created_year_to_date_allocated_target,
    
    -- Churn/Contraction Amount 
    targets_monthly.churn_contraction_amount_monthly_allocated_target,
    targets_quarterly.churn_contraction_amount_quarterly_allocated_target,
    targets_yearly.churn_contraction_amount_yearly_allocated_target,
    targets_to_date.churn_contraction_amount_month_to_date_allocated_target,
    targets_to_date.churn_contraction_amount_quarter_to_date_allocated_target,
    targets_to_date.churn_contraction_amount_year_to_date_allocated_target
  FROM targets_daily
  LEFT JOIN targets_monthly
    ON targets_daily.target_month_id = targets_monthly.target_month_id
    AND targets_daily.target_category_sk = targets_monthly.target_category_sk

  LEFT JOIN targets_quarterly
    ON targets_daily.fiscal_quarter_name_fy = targets_quarterly.fiscal_quarter_name_fy
    AND targets_daily.target_category_sk = targets_quarterly.target_category_sk

  LEFT JOIN targets_yearly
    ON targets_daily.fiscal_year = targets_yearly.fiscal_year
    AND targets_daily.target_category_sk = targets_yearly.target_category_sk 

  LEFT JOIN targets_to_date
    ON targets_daily.target_date_id = targets_to_date.target_date_id
    AND targets_daily.target_category_sk = targets_to_date.target_category_sk

  {# WHERE targets_daily.target_date = targets_daily.last_day_of_fiscal_year -- to be removed after testing #}
  
)
select *
from final
{# limit 1 #}



{# select *
from final 
where FISCAL_QUARTER_NAME_FY = 'FY25-Q2'
limit 2 #}

{# SELECT sum(new_logos_yearly_allocated_target) 
FROM final
WHERE fiscal_year = '2025' #}

{# SELECT sum(new_logos_quarterly_allocated_target)
FROM final
WHERE FISCAL_QUARTER_NAME_FY = 'FY25-Q2' #}

{# new_logos_yearly_allocated_target #}

{# where dim_crm_user_hierarchy_sk = 'ENTG-APAC-APACCOM-APACCOM-SMB-2024'
and dim_sales_qualified_source_id = 'fece3146e515e7d76f3b5e4aea101f06'
and dim_order_type_id = 'afc8fe87cec7435c0e7d6098d6ed1bb1'
and target_date = '2023-04-01' #}






{# 

DEALS_DAILY_ALLOCATED_TARGET: 0.44022 ✓
DEALS_MONTHLY_ALLOCATED_TARGET: 13.2066 ✓
DEALS_QUARTERLY_ALLOCATED_TARGET: 39.6198 ✓
DEALS_YEARLY_ALLOCATED_TARGET: 159.2198 ✓
DEALS_MONTH_TO_DATE_ALLOCATED_TARGET: 0.44022 ✓
DEALS_QUARTER_TO_DATE_ALLOCATED_TARGET: 26.85342 ✓
DEALS_YEAR_TO_DATE_ALLOCATED_TARGET: 26.85342 ✓ #}

-- to test against rpt_gtm_pivoted_targets #}