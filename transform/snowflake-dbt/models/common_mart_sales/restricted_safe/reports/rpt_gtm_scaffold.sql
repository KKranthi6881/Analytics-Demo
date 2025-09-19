{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('dim_date','dim_date'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy'),
    ('dim_order_type', 'dim_order_type'),
    ('dim_sales_qualified_source', 'dim_sales_qualified_source'),
    ('rpt_gtm_crm_actuals','rpt_gtm_crm_actuals'),
    ('rpt_gtm_pivoted_targets', 'rpt_gtm_pivoted_targets'),
    ('rpt_crm_opportunity_pipeline_snapshot', 'rpt_crm_opportunity_pipeline_snapshot')
]) }},

mart_crm_opportunity_daily_snapshot_filtered AS (

  SELECT *
  FROM {{ ref('mart_crm_opportunity_daily_snapshot') }}
  -- Last 6 quarters timeframe is sufficient for Metrics Pack workbook use cases
  WHERE snapshot_first_day_of_fiscal_quarter >= DATEADD('quarter', -6, current_first_day_of_fiscal_quarter)

),

close_fiscal_quarters AS (

  SELECT DISTINCT 
    fiscal_quarter_name_fy AS close_fiscal_quarter_name
  FROM dim_date
  WHERE 
    date_actual  > DATEADD('year', -1, current_first_day_of_fiscal_year)
    AND date_actual <= DATEADD('year', +1, current_first_day_of_fiscal_year)

),

--scaffold
scaffold AS (

  -- live actuals
  SELECT DISTINCT
    rpt_gtm_crm_actuals.actual_date_id                AS date_id,
    rpt_gtm_crm_actuals.dim_crm_current_account_set_hierarchy_sk,
    rpt_gtm_crm_actuals.dim_order_type_id,
    rpt_gtm_crm_actuals.dim_sales_qualified_source_id
  FROM rpt_gtm_crm_actuals

  UNION

  -- pipeline snapshot actuals
  SELECT DISTINCT
    dim_date.date_id,
    dim_crm_user_hierarchy_sk                         AS dim_crm_current_account_set_hierarchy_sk,
    dim_order_type.dim_order_type_id,
    dim_sales_qualified_source.dim_sales_qualified_source_id
  FROM rpt_crm_opportunity_pipeline_snapshot
  LEFT JOIN dim_date
    ON rpt_crm_opportunity_pipeline_snapshot.pipeline_created_date = dim_date.date_actual
  LEFT JOIN dim_order_type
    ON rpt_crm_opportunity_pipeline_snapshot.order_type = dim_order_type.order_type_name
  LEFT JOIN dim_sales_qualified_source
    ON rpt_crm_opportunity_pipeline_snapshot.sales_qualified_source_name = dim_sales_qualified_source.sales_qualified_source_name
  
  UNION

  -- filtered mart_crm_opportunity_daily_snapshot
  SELECT DISTINCT
    dim_date.date_id,
    dim_crm_current_account_set_hierarchy_sk,
    dim_order_type.dim_order_type_id,
    dim_sales_qualified_source.dim_sales_qualified_source_id
  FROM mart_crm_opportunity_daily_snapshot_filtered
  LEFT JOIN dim_date
    ON mart_crm_opportunity_daily_snapshot_filtered.snapshot_date = dim_date.date_actual
  LEFT JOIN dim_order_type
    ON mart_crm_opportunity_daily_snapshot_filtered.order_type = dim_order_type.order_type_name
  LEFT JOIN dim_sales_qualified_source
    ON mart_crm_opportunity_daily_snapshot_filtered.sales_qualified_source_name = dim_sales_qualified_source.sales_qualified_source_name

  UNION

  --targets
  SELECT DISTINCT
    rpt_gtm_pivoted_targets.target_date_id,
    rpt_gtm_pivoted_targets.dim_crm_user_hierarchy_sk AS dim_crm_current_account_set_hierarchy_sk,
    rpt_gtm_pivoted_targets.dim_order_type_id,
    rpt_gtm_pivoted_targets.dim_sales_qualified_source_id
  FROM rpt_gtm_pivoted_targets

),

base AS (
  SELECT
    scaffold.date_id,
    scaffold.dim_crm_current_account_set_hierarchy_sk,
    scaffold.dim_order_type_id,
    scaffold.dim_sales_qualified_source_id,
    dim_crm_user_hierarchy.crm_user_geo,
    dim_crm_user_hierarchy.crm_user_region,
    dim_crm_user_hierarchy.crm_user_area,
    dim_crm_user_hierarchy.crm_user_business_unit,
    dim_crm_user_hierarchy.crm_user_sales_segment,
    dim_crm_user_hierarchy.crm_user_role_level_1,
    dim_crm_user_hierarchy.crm_user_role_level_2,
    dim_crm_user_hierarchy.crm_user_role_level_3,
    dim_crm_user_hierarchy.crm_user_role_level_4,
    dim_crm_user_hierarchy.crm_user_role_level_5,
    dim_crm_user_hierarchy.crm_user_role_name,
    dim_crm_user_hierarchy.crm_user_geo_pubsec_segment,
    dim_order_type.order_type_grouped,
    dim_order_type.order_type_name,
    dim_sales_qualified_source.sales_qualified_source_name,
    dim_sales_qualified_source.sales_qualified_source_grouped,
    dim_date.fiscal_quarter_name_fy,
    dim_date.date_actual,
    dim_date.day_of_fiscal_quarter,
    dim_date.day_of_month,
    dim_date.day_of_fiscal_year,
    dim_date.day_of_year,
    dim_date.first_day_of_month,
    dim_date.first_day_of_fiscal_quarter,
    dim_date.last_day_of_fiscal_quarter,
    dim_date.last_day_of_fiscal_year,
    dim_date.last_day_of_month,
    dim_date.first_day_of_fiscal_year,
    dim_date.fiscal_month_name,
    dim_date.fiscal_year,
    dim_date.first_day_of_year,
    dim_date.week_of_fiscal_quarter, 
    dim_date.current_week_of_fiscal_quarter_normalised,
    dim_date.current_first_day_of_fiscal_quarter,
    dim_date.day_of_fiscal_quarter_normalised,
    dim_date.week_of_fiscal_quarter_normalised,
    dim_date.day_of_fiscal_year_normalised,
    dim_date.fiscal_quarters_ago,
    DATEDIFF(quarter, dim_date.first_day_of_fiscal_quarter , dim_date.current_first_day_of_fiscal_quarter) as relative_quarter,
    close_fiscal_quarters.close_fiscal_quarter_name
  FROM scaffold
  INNER JOIN dim_crm_user_hierarchy
    ON scaffold.dim_crm_current_account_set_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  INNER JOIN dim_order_type
    ON scaffold.dim_order_type_id = dim_order_type.dim_order_type_id
  INNER JOIN dim_sales_qualified_source
    ON scaffold.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
  FULL OUTER JOIN dim_date
    ON scaffold.date_id = dim_date.date_id
  -- Cross-join close fiscal quarters to include dimension combinations needed for joining the pipeline coverage report table
  CROSS JOIN close_fiscal_quarters
)

SELECT *
FROM base
