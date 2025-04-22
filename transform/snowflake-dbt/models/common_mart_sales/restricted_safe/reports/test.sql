WITH rpt_gtm_crm_actuals AS (

    SELECT * 
    FROM "PROD".restricted_safe_common_mart_sales.rpt_gtm_crm_actuals
    LEFT JOIN "PROD".restricted_safe_common_mart_sales.mart_crm_opportunity_v2
    ON rpt_gtm_crm_actuals.dim_crm_opportunity_id = mart_crm_opportunity_v2.dim_crm_opportunity_id

), rpt_gtm_pivoted_targets AS (

    SELECT * 
    FROM "PROD".restricted_safe_common_mart_sales.rpt_gtm_pivoted_targets

), dim_date AS (

    SELECT * 
    FROM "PROD".common.dim_date

), dim_crm_user_hierarchy AS (

    SELECT * 
    FROM "PROD".common.dim_crm_user_hierarchy

), dim_order_type AS (

    SELECT * 
    FROM "PROD".common.dim_order_type

), dim_sales_qualified_source AS (

    SELECT * 
    FROM "PROD".common.dim_sales_qualified_source

),

-- Get all unique hierarchy SKs
unique_hierarchy_sks AS (
  SELECT DISTINCT dim_crm_user_hierarchy_sk
  FROM dim_crm_user_hierarchy
  WHERE fiscal_year >= 2025
),

-- Get all unique date_ids by fiscal quarter
unique_dates AS (
  SELECT 
    date_id,
    fiscal_quarter_name_fy
  FROM dim_date
  WHERE fiscal_year IN ('2025', '2026')
),

-- Get all unique order types
unique_order_types AS (
  SELECT DISTINCT dim_order_type_id
  FROM dim_order_type
),

-- Get all unique sales qualified sources
unique_sqs AS (
  SELECT DISTINCT dim_sales_qualified_source_id
  FROM dim_sales_qualified_source
),

-- Get all unique base prospect report segments
unique_base_prospect_segments AS (
  SELECT DISTINCT base_prospect_report_segment
  FROM rpt_gtm_crm_actuals
  WHERE fiscal_year IN ('2025', '2026')
),

-- Create complete scaffold with cross joins
scaffold AS (
  -- Cross join all dimensions to create complete scaffold
  SELECT
    d.date_id,
    h.dim_crm_user_hierarchy_sk AS dim_crm_current_account_set_hierarchy_sk,
    o.dim_order_type_id,
    s.dim_sales_qualified_source_id,
    d.fiscal_quarter_name_fy,
    bps.base_prospect_report_segment
  FROM unique_dates d
  CROSS JOIN unique_hierarchy_sks h
  CROSS JOIN unique_order_types o
  CROSS JOIN unique_sqs s
  CROSS JOIN unique_base_prospect_segments bps
),

base AS (
  SELECT
    scaffold.date_id,
    scaffold.dim_crm_current_account_set_hierarchy_sk,
    scaffold.dim_order_type_id,
    scaffold.dim_sales_qualified_source_id,
    scaffold.base_prospect_report_segment,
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
    dim_date.first_day_of_year
  FROM scaffold
  INNER JOIN dim_crm_user_hierarchy
    ON scaffold.dim_crm_current_account_set_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  INNER JOIN dim_order_type
    ON scaffold.dim_order_type_id = dim_order_type.dim_order_type_id
  INNER JOIN dim_sales_qualified_source
    ON scaffold.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
  INNER JOIN dim_date
    ON scaffold.date_id = dim_date.date_id
)

SELECT *
FROM base


;
-- targets


WITH prep_crm_user_hierarchy AS (

    SELECT * 
    FROM "PROD".common_prep.prep_crm_user_hierarchy

), sales_qualified_source AS (

    SELECT * 
    FROM "PROD".common_prep.prep_sales_qualified_source

), order_type AS (

    SELECT * 
    FROM "PROD".common_prep.prep_order_type

), prep_sales_funnel_target AS (

    SELECT * 
    FROM "PROD".restricted_safe_common_prep.prep_sales_funnel_target
    WHERE fiscal_year = 2026
    AND kpi_name = 'New Logos'

), prep_sales_funnel_kpi AS (

    SELECT * 
    FROM "PROD".common_prep.prep_sales_funnel_kpi

), prep_date AS (

    SELECT * 
    FROM "PROD".common_prep.prep_date

)

, final_targets AS (

    SELECT
      md5(cast(coalesce(cast(prep_sales_funnel_target.dim_crm_user_hierarchy_sk as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_sales_funnel_target.fiscal_year as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_sales_funnel_target.kpi_name as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_sales_funnel_target.first_day_of_month as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_sales_funnel_target.sales_qualified_source as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_sales_funnel_target.order_type as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_sales_funnel_target.user_geo as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_sales_funnel_target.user_segment as TEXT), '_dbt_utils_surrogate_key_null_') as TEXT))                                                AS sales_funnel_target_id,
     prep_sales_funnel_target.user_segment,
     prep_sales_funnel_target.kpi_name,
     prep_sales_funnel_kpi.dim_sales_funnel_kpi_sk,
     prep_date.date_id                                                                AS target_month_id,
     prep_sales_funnel_target.first_day_of_month,
     prep_sales_funnel_target.fiscal_year,
     prep_sales_funnel_target.sales_qualified_source                                  AS sales_qualified_source,
     

  COALESCE(sales_qualified_source.dim_sales_qualified_source_id, MD5(-1)) 

    AS dim_sales_qualified_source_id,
     prep_sales_funnel_target.order_type,
     

  COALESCE(order_type.dim_order_type_id, MD5(-1)) 

                            AS dim_order_type_id,
     prep_sales_funnel_target.area                                                    AS crm_user_sales_segment_geo_region_area,
     prep_crm_user_hierarchy.dim_crm_user_hierarchy_id                                AS dim_crm_user_hierarchy_live_id,
     prep_crm_user_hierarchy.dim_crm_user_business_unit_id,
     prep_crm_user_hierarchy.dim_crm_user_sales_segment_id,
     prep_crm_user_hierarchy.dim_crm_user_geo_id,
     prep_crm_user_hierarchy.dim_crm_user_region_id,
     prep_crm_user_hierarchy.dim_crm_user_area_id,
     prep_crm_user_hierarchy.dim_crm_user_hierarchy_id                                AS dim_crm_user_hierarchy_stamped_id,
     

  COALESCE(prep_crm_user_hierarchy.dim_crm_user_hierarchy_sk, MD5(-1)) 

       AS dim_crm_user_hierarchy_sk,
     prep_sales_funnel_target.dim_crm_user_hierarchy_sk                               AS target_dim_crm_user_hierarchy_sk,
     prep_crm_user_hierarchy.dim_crm_user_business_unit_id                            AS dim_crm_opp_owner_business_unit_stamped_id,
     prep_crm_user_hierarchy.dim_crm_user_sales_segment_id                            AS dim_crm_opp_owner_sales_segment_stamped_id,
     prep_crm_user_hierarchy.dim_crm_user_geo_id                                      AS dim_crm_opp_owner_geo_stamped_id,
     prep_crm_user_hierarchy.dim_crm_user_region_id                                   AS dim_crm_opp_owner_region_stamped_id,
     prep_crm_user_hierarchy.dim_crm_user_area_id                                     AS dim_crm_opp_owner_area_stamped_id,
     prep_crm_user_hierarchy.dim_crm_user_role_name_id                                AS dim_crm_opp_owner_role_name_id,
     prep_crm_user_hierarchy.dim_crm_user_role_level_1_id                             AS dim_crm_opp_owner_role_level_1_id,
     prep_crm_user_hierarchy.dim_crm_user_role_level_2_id                             AS dim_crm_opp_owner_role_level_2_id,
     prep_crm_user_hierarchy.dim_crm_user_role_level_3_id                             AS dim_crm_opp_owner_role_level_3_id,
     prep_crm_user_hierarchy.dim_crm_user_role_level_4_id                             AS dim_crm_opp_owner_role_level_4_id,
     prep_crm_user_hierarchy.dim_crm_user_role_level_5_id                             AS dim_crm_opp_owner_role_level_5_id,
     SUM(prep_sales_funnel_target.allocated_target)                                   AS allocated_target
    FROM prep_sales_funnel_target
    LEFT JOIN sales_qualified_source
      ON trim(
        lower(
            regexp_replace(
                regexp_replace(
                    regexp_replace(
                        prep_sales_funnel_target.sales_qualified_source
                    , '\\s+\\|{2}\\s+', '|')
                , '[ ]{2,}', ' ')
            , '[^A-Za-z0-9|]', '')
            )
        ) = trim(
        lower(
            regexp_replace(
                regexp_replace(
                    regexp_replace(
                        sales_qualified_source.sales_qualified_source_name
                    , '\\s+\\|{2}\\s+', '|')
                , '[ ]{2,}', ' ')
            , '[^A-Za-z0-9|]', '')
            )
        )
    LEFT JOIN order_type
      ON trim(
        lower(
            regexp_replace(
                regexp_replace(
                    regexp_replace(
                        prep_sales_funnel_target.order_type
                    , '\\s+\\|{2}\\s+', '|')
                , '[ ]{2,}', ' ')
            , '[^A-Za-z0-9|]', '')
            )
        ) = trim(
        lower(
            regexp_replace(
                regexp_replace(
                    regexp_replace(
                        order_type.order_type_name
                    , '\\s+\\|{2}\\s+', '|')
                , '[ ]{2,}', ' ')
            , '[^A-Za-z0-9|]', '')
            )
        )
    LEFT JOIN prep_crm_user_hierarchy
      ON prep_sales_funnel_target.dim_crm_user_hierarchy_sk = prep_crm_user_hierarchy.dim_crm_user_hierarchy_sk
        AND prep_sales_funnel_target.fiscal_year = prep_crm_user_hierarchy.fiscal_year
    LEFT JOIN prep_sales_funnel_kpi
      ON trim(
        lower(
            regexp_replace(
                regexp_replace(
                    regexp_replace(
                        prep_sales_funnel_kpi.sales_funnel_kpi_name
                    , '\\s+\\|{2}\\s+', '|')
                , '[ ]{2,}', ' ')
            , '[^A-Za-z0-9|]', '')
            )
        ) = trim(
        lower(
            regexp_replace(
                regexp_replace(
                    regexp_replace(
                        prep_sales_funnel_target.kpi_name
                    , '\\s+\\|{2}\\s+', '|')
                , '[ ]{2,}', ' ')
            , '[^A-Za-z0-9|]', '')
            )
        )
    LEFT JOIN prep_date
      ON prep_date.date_actual = prep_sales_funnel_target.first_day_of_month
    group by 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31

)

, first_table_final AS (
SELECT
      *
FROM final_targets),


fct_sales_funnel_target AS (

    SELECT * 
    FROM first_table_final

), prep_date AS (

    SELECT * 
    FROM "PROD".common_prep.prep_date

)

, daily_targets AS (

    SELECT
      md5(cast(coalesce(cast(fct_sales_funnel_target.sales_funnel_target_id as TEXT), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(prep_date.date_day as TEXT), '_dbt_utils_surrogate_key_null_') as TEXT))
                                                                                        AS sales_funnel_target_daily_pk,
      prep_date.date_day                                                                AS target_date,
      prep_date.date_id                                                                 AS target_date_id,
      DATEADD('day', 1, target_date)                                                    AS report_target_date,
      DATEDIFF('day', fct_sales_funnel_target.first_day_of_month, prep_date.last_day_of_month) + 1   
                                                                                        AS days_of_month,
      prep_date.first_day_of_week,
      prep_date.fiscal_quarter_name,
      prep_date.fiscal_quarter_name_fy,
      fct_sales_funnel_target."SALES_FUNNEL_TARGET_ID",
  fct_sales_funnel_target."KPI_NAME",
  fct_sales_funnel_target."DIM_SALES_FUNNEL_KPI_SK",
  fct_sales_funnel_target."TARGET_MONTH_ID",
  fct_sales_funnel_target."FIRST_DAY_OF_MONTH",
  fct_sales_funnel_target."FISCAL_YEAR",
  fct_sales_funnel_target."SALES_QUALIFIED_SOURCE",
  fct_sales_funnel_target."DIM_SALES_QUALIFIED_SOURCE_ID",
  fct_sales_funnel_target."ORDER_TYPE",
  fct_sales_funnel_target."DIM_ORDER_TYPE_ID",
  fct_sales_funnel_target."CRM_USER_SALES_SEGMENT_GEO_REGION_AREA",
  fct_sales_funnel_target."DIM_CRM_USER_HIERARCHY_LIVE_ID",
  fct_sales_funnel_target."DIM_CRM_USER_BUSINESS_UNIT_ID",
  fct_sales_funnel_target."DIM_CRM_USER_SALES_SEGMENT_ID",
  fct_sales_funnel_target."DIM_CRM_USER_GEO_ID",
  fct_sales_funnel_target."DIM_CRM_USER_REGION_ID",
  fct_sales_funnel_target."DIM_CRM_USER_AREA_ID",
  fct_sales_funnel_target."DIM_CRM_USER_HIERARCHY_STAMPED_ID",
  fct_sales_funnel_target."DIM_CRM_USER_HIERARCHY_SK",
  fct_sales_funnel_target."TARGET_DIM_CRM_USER_HIERARCHY_SK",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_BUSINESS_UNIT_STAMPED_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_SALES_SEGMENT_STAMPED_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_GEO_STAMPED_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_REGION_STAMPED_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_AREA_STAMPED_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_ROLE_NAME_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_ROLE_LEVEL_1_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_ROLE_LEVEL_2_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_ROLE_LEVEL_3_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_ROLE_LEVEL_4_ID",
  fct_sales_funnel_target."DIM_CRM_OPP_OWNER_ROLE_LEVEL_5_ID",
  fct_sales_funnel_target."ALLOCATED_TARGET",
      fct_sales_funnel_target.allocated_target                                          AS monthly_allocated_target,
      fct_sales_funnel_target.allocated_target / days_of_month                          AS daily_allocated_target
    FROM fct_sales_funnel_target
    INNER JOIN prep_date
      ON fct_sales_funnel_target.first_day_of_month = prep_date.first_day_of_month

), qtd_mtd_target AS (

    SELECT
      daily_targets.*,
      SUM(daily_allocated_target) OVER(PARTITION BY kpi_name, dim_crm_user_hierarchy_sk, dim_order_type_id,
                              dim_sales_qualified_source_id, first_day_of_week ORDER BY target_date)    AS wtd_allocated_target,
      SUM(daily_allocated_target) OVER(PARTITION BY kpi_name, dim_crm_user_hierarchy_sk, dim_order_type_id,
                              dim_sales_qualified_source_id, first_day_of_month ORDER BY target_date)   AS mtd_allocated_target,
      SUM(daily_allocated_target) OVER(PARTITION BY kpi_name, dim_crm_user_hierarchy_sk, dim_order_type_id,
                              dim_sales_qualified_source_id, fiscal_quarter_name ORDER BY target_date)  AS qtd_allocated_target,
      SUM(daily_allocated_target) OVER(PARTITION BY kpi_name, dim_crm_user_hierarchy_sk, dim_order_type_id,
                              dim_sales_qualified_source_id, fiscal_year ORDER BY target_date)          AS ytd_allocated_target
    FROM daily_targets

)

SELECT DISTINCT
      user_segment
FROM qtd_mtd_target

