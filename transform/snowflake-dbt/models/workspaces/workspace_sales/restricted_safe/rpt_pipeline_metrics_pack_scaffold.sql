{{ simple_cte([
    ('dim_date','dim_date'),
    ('mart_sales_funnel_target_daily', 'mart_sales_funnel_target_daily'),
    ('rpt_crm_opportunity_pipeline_snapshot', 'rpt_crm_opportunity_pipeline_snapshot'),
    ('rpt_starting_pipeline_movement', 'rpt_starting_pipeline_movement')
]) }},

mart_crm_opportunity_daily_snapshot_filtered AS (

  SELECT * FROM {{ ref('mart_crm_opportunity_daily_snapshot') }}
  WHERE snapshot_first_day_of_fiscal_quarter >= DATEADD('quarter', -6, current_first_day_of_fiscal_quarter)

),

date_boundaries_pipeline_snapshot AS (

  SELECT 
    DATEADD('day', -1, MIN(pipeline_created_date)) AS min_pipeline_date,
    MAX(pipeline_created_date)                     AS max_pipeline_date
  FROM rpt_crm_opportunity_pipeline_snapshot

),

date_boundaries_mart_crm_opp_snapshot AS (

  SELECT 
    DATEADD('day', -1, MIN(snapshot_date))         AS min_snapshot_date,
    MAX(snapshot_date)                             AS max_snapshot_date
  FROM mart_crm_opportunity_daily_snapshot_filtered

),

rpt_crm_opportunity_pipeline_snapshot_dimensions AS (

  SELECT DISTINCT
    report_role_level_1 AS role_level_1,
    report_role_level_2 AS role_level_2,
    report_role_level_3 AS role_level_3,
    report_geo_pubsec_segment,
    order_type_grouped,
    sdr_sqs_or_not      AS sales_qualified_source_name
  FROM rpt_crm_opportunity_pipeline_snapshot

),

mart_crm_opportunity_daily_snapshot_dimensions AS (

  SELECT DISTINCT
    report_role_level_1 AS role_level_1,
    report_role_level_2 AS role_level_2,
    report_role_level_3 AS role_level_3,
    report_geo_pubsec_segment,
    order_type          AS order_type_grouped,
    sales_qualified_source_name
  FROM mart_crm_opportunity_daily_snapshot_filtered

),

dim_date_enriched AS (

  SELECT
    -- the reserved keyword 'date' is used as a field name to avoid breaking changes in the Pipeline Metrics Pack dashboard
    date_actual                                                                           AS date,
    fiscal_quarter_name_fy                                                                AS fiscal_quarter_name,
    DATEDIFF('quarter', first_day_of_fiscal_quarter, current_first_day_of_fiscal_quarter) AS relative_quarter,
    week_of_fiscal_quarter_normalised                                                     AS week_of_fiscal_quarter,
    current_week_of_fiscal_quarter_normalised,
    day_of_fiscal_quarter_normalised                                                      AS day_of_fiscal_quarter,
    current_day_of_fiscal_quarter_normalised,
    fiscal_year,
    current_fiscal_year
  FROM dim_date

),

rpt_crm_opportunity_pipeline_snapshot_scaffold AS (

  SELECT
    rpt_crm_opportunity_pipeline_snapshot_dimensions.role_level_1,
    rpt_crm_opportunity_pipeline_snapshot_dimensions.role_level_2,
    rpt_crm_opportunity_pipeline_snapshot_dimensions.role_level_3,
    rpt_crm_opportunity_pipeline_snapshot_dimensions.report_geo_pubsec_segment,
    rpt_crm_opportunity_pipeline_snapshot_dimensions.order_type_grouped,
    rpt_crm_opportunity_pipeline_snapshot_dimensions.sales_qualified_source_name,
    dim_date_enriched.fiscal_quarter_name,

    dim_date_enriched.date,
    dim_date_enriched.relative_quarter,
    dim_date_enriched.week_of_fiscal_quarter,
    dim_date_enriched.current_week_of_fiscal_quarter_normalised,
    dim_date_enriched.day_of_fiscal_quarter,
    dim_date_enriched.current_day_of_fiscal_quarter_normalised
  
  FROM rpt_crm_opportunity_pipeline_snapshot_dimensions
  CROSS JOIN dim_date_enriched
  CROSS JOIN date_boundaries_pipeline_snapshot
  WHERE 
    dim_date_enriched.date > date_boundaries_pipeline_snapshot.min_pipeline_date
    AND dim_date_enriched.date <= date_boundaries_pipeline_snapshot.max_pipeline_date

),

target_scaffold AS (

  SELECT DISTINCT
    crm_user_role_level_1                                                                                   AS role_level_1,
    crm_user_role_level_2                                                                                   AS role_level_2,
    crm_user_role_level_3                                                                                   AS role_level_3,
    IFF(crm_user_role_level_2 = 'AMER_PUBSEC', 'AMER-PUBSEC', crm_user_role_level_1)                        AS report_geo_pubsec_segment,
    order_type_grouped,
    sales_qualified_source_name,
    dim_date.fiscal_quarter_name_fy                                                                         AS fiscal_quarter_name,
    dim_date.date_actual                                                                                    AS date,
    DATEDIFF('quarter', dim_date.first_day_of_fiscal_quarter, dim_date.current_first_day_of_fiscal_quarter) AS relative_quarter,
    dim_date.week_of_fiscal_quarter_normalised                                                              AS week_of_fiscal_quarter,
    dim_date.current_week_of_fiscal_quarter_normalised                                                      AS current_week_of_fiscal_quarter_normalised,
    dim_date.day_of_fiscal_quarter_normalised                                                               AS day_of_fiscal_quarter,
    dim_date.current_day_of_fiscal_quarter_normalised                                                       AS current_day_of_fiscal_quarter_normalised
  FROM mart_sales_funnel_target_daily
  LEFT JOIN dim_date
    ON mart_sales_funnel_target_daily.target_date = dim_date.date_actual
  WHERE dim_date.fiscal_year = dim_date.current_fiscal_year

),


mart_crm_opportunity_daily_snapshot_scaffold as (

  SELECT
    mart_crm_opportunity_daily_snapshot_dimensions.role_level_1,
    mart_crm_opportunity_daily_snapshot_dimensions.role_level_2,
    mart_crm_opportunity_daily_snapshot_dimensions.role_level_3,
    mart_crm_opportunity_daily_snapshot_dimensions.report_geo_pubsec_segment,
    mart_crm_opportunity_daily_snapshot_dimensions.order_type_grouped,
    mart_crm_opportunity_daily_snapshot_dimensions.sales_qualified_source_name,
    dim_date_enriched.fiscal_quarter_name,
    dim_date_enriched.date,
    dim_date_enriched.relative_quarter,
    dim_date_enriched.week_of_fiscal_quarter,
    dim_date_enriched.current_week_of_fiscal_quarter_normalised,
    dim_date_enriched.day_of_fiscal_quarter,
    dim_date_enriched.current_day_of_fiscal_quarter_normalised
  FROM mart_crm_opportunity_daily_snapshot_dimensions
  CROSS JOIN dim_date_enriched
  CROSS JOIN date_boundaries_mart_crm_opp_snapshot
  WHERE 
    dim_date_enriched.date > date_boundaries_mart_crm_opp_snapshot.min_snapshot_date
    AND dim_date_enriched.date <= date_boundaries_mart_crm_opp_snapshot.max_snapshot_date

),

week_minus_one_q1_scaffold AS (

  SELECT DISTINCT
    report_role_level_1                                                                                     AS role_level_1,
    report_role_level_2                                                                                     AS role_level_2,
    report_role_level_3                                                                                     AS role_level_3,
    report_geo_pubsec_segment,
    NULL                                                                                                    AS order_type_grouped,
    sales_qualified_source_name,
    close_fiscal_quarter_name                                                                               AS fiscal_quarter_name,
    NULL                                                                                                    AS date,  -- No specific date for week -1
    NULL                                                                                                    AS relative_quarter,
    -1                                                                                                      AS week_of_fiscal_quarter,
    NULL                                                                                                    AS current_week_of_fiscal_quarter_normalised,
    NULL                                                                                                    AS day_of_fiscal_quarter,
    NULL                                                                                                    AS current_day_of_fiscal_quarter_normalised
  FROM rpt_starting_pipeline_movement
  WHERE 
    week_of_fiscal_quarter_normalised = -1
    AND close_fiscal_quarter_name LIKE '%-Q1'  -- Only Q1 quarters need this fix

),

union_scaffold AS (

  SELECT * FROM rpt_crm_opportunity_pipeline_snapshot_scaffold

  UNION

  SELECT * FROM target_scaffold

  UNION

  SELECT * FROM mart_crm_opportunity_daily_snapshot_scaffold

  UNION

  SELECT * FROM week_minus_one_q1_scaffold

)

SELECT
  {{ dbt_utils.generate_surrogate_key([
    'date', 'relative_quarter',
    'role_level_1', 'role_level_2', 'role_level_3', 'report_geo_pubsec_segment', 
    'order_type_grouped', 'sales_qualified_source_name']) 
  }} AS rpt_pipelne_metrics_pack_scaffold_sk,
  *
FROM union_scaffold