{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('dim_crm_opportunity_flags', 'dim_crm_opportunity_flags'),
    ('fct_crm_person', 'fct_crm_person'),
    ('dim_date', 'dim_date'),
    ('prep_order_type', 'prep_order_type'),
    ('prep_crm_user_hierarchy', 'prep_crm_user_hierarchy'),
    ('prep_crm_account', 'prep_crm_account'),
    ('dim_crm_user', 'dim_crm_user')
]) }}

, fct_crm_opportunity AS (

  SELECT *
  FROM {{ ref('fct_crm_opportunity', v=2) }}

)

, opportunity_user_fields AS (
  -- This CTE calculates all the user hierarchy fields from the V1 fact table
  SELECT
    fct_crm_opportunity.dim_crm_opportunity_id,
    
    -- Opportunity owner stamped fields
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_business_unit_id') }}     AS dim_crm_opp_owner_business_unit_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_sales_segment_id') }}     AS dim_crm_opp_owner_sales_segment_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_geo_id') }}               AS dim_crm_opp_owner_geo_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_region_id') }}            AS dim_crm_opp_owner_region_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_area_id') }}              AS dim_crm_opp_owner_area_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_name_id') }}         AS dim_crm_opp_owner_role_name_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_1_id') }}      AS dim_crm_opp_owner_role_level_1_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_2_id') }}      AS dim_crm_opp_owner_role_level_2_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_3_id') }}      AS dim_crm_opp_owner_role_level_3_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_4_id') }}      AS dim_crm_opp_owner_role_level_4_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_5_id') }}      AS dim_crm_opp_owner_role_level_5_id,
    
    -- Account owner fields - only those used in the IFF statements
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_business_unit_id') }}          AS dim_crm_account_user_business_unit_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_sales_segment_id') }}          AS dim_crm_account_user_sales_segment_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_geo_id') }}                    AS dim_crm_account_user_geo_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_region_id') }}                 AS dim_crm_account_user_region_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_area_id') }}                   AS dim_crm_account_user_area_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_name_id') }}              AS dim_crm_account_user_role_name_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_1_id') }}           AS dim_crm_account_user_role_level_1_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_2_id') }}           AS dim_crm_account_user_role_level_2_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_3_id') }}           AS dim_crm_account_user_role_level_3_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_4_id') }}           AS dim_crm_account_user_role_level_4_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_5_id') }}           AS dim_crm_account_user_role_level_5_id,
    
    -- Preserve the hierarchy SK from fct_crm_opportunity
    fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk
  FROM fct_crm_opportunity
  LEFT JOIN prep_crm_user_hierarchy
    ON fct_crm_opportunity.dim_crm_opp_owner_stamped_hierarchy_sk = prep_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  LEFT JOIN prep_crm_account
    ON fct_crm_opportunity.dim_crm_account_id = prep_crm_account.dim_crm_account_id
  LEFT JOIN dim_crm_user AS sales_rep_account
    ON prep_crm_account.dim_crm_user_id = sales_rep_account.dim_crm_user_id
)

, opportunity_hierarchy_info AS (
  -- This CTE calculates the account set hierarchy fields once using the user fields from opportunity_user_fields
  SELECT
    opportunity_user_fields.dim_crm_opportunity_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_sales_segment_id,
        opportunity_user_fields.dim_crm_opp_owner_sales_segment_stamped_id)    AS dim_crm_current_account_set_sales_segment_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_geo_id,
        opportunity_user_fields.dim_crm_opp_owner_geo_stamped_id)              AS dim_crm_current_account_set_geo_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_region_id,
        opportunity_user_fields.dim_crm_opp_owner_region_stamped_id)           AS dim_crm_current_account_set_region_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_area_id,
        opportunity_user_fields.dim_crm_opp_owner_area_stamped_id)             AS dim_crm_current_account_set_area_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_business_unit_id,
        opportunity_user_fields.dim_crm_opp_owner_business_unit_stamped_id)    AS dim_crm_current_account_set_business_unit_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_role_name_id,
        opportunity_user_fields.dim_crm_opp_owner_role_name_id)                AS dim_crm_current_account_set_role_name_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_role_level_1_id,
        opportunity_user_fields.dim_crm_opp_owner_role_level_1_id)             AS dim_crm_current_account_set_role_level_1_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_role_level_2_id,
        opportunity_user_fields.dim_crm_opp_owner_role_level_2_id)             AS dim_crm_current_account_set_role_level_2_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_role_level_3_id,
        opportunity_user_fields.dim_crm_opp_owner_role_level_3_id)             AS dim_crm_current_account_set_role_level_3_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_role_level_4_id,
        opportunity_user_fields.dim_crm_opp_owner_role_level_4_id)             AS dim_crm_current_account_set_role_level_4_id,
    IFF(dim_date.fiscal_year < dim_date.current_fiscal_year,
        opportunity_user_fields.dim_crm_account_user_role_level_5_id,
        opportunity_user_fields.dim_crm_opp_owner_role_level_5_id)             AS dim_crm_current_account_set_role_level_5_id,
    opportunity_user_fields.dim_crm_current_account_set_hierarchy_sk
  FROM opportunity_user_fields
  LEFT JOIN fct_crm_opportunity
    ON opportunity_user_fields.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_date
    ON fct_crm_opportunity.close_date_id = dim_date.date_id

)


, first_order_key AS (

  SELECT dim_order_type_id
  FROM prep_order_type
  WHERE order_type_name = '1. New - First Order'

)
, base_net_arr AS (
  SELECT
    fct_crm_opportunity.close_date_id                         AS actual_date_id,
    fct_crm_opportunity.close_date::DATE                      AS actual_date,
    'Net ARR'                                                 AS sales_funnel_kpi_name,
    fct_crm_opportunity.dim_crm_opportunity_id,
    fct_crm_opportunity.dim_crm_account_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_crm_person_id,
    fct_crm_opportunity.dim_order_type_id,
    fct_crm_opportunity.dim_sales_qualified_source_id,

    fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk   AS dim_hierarchy_sk,
    dim_crm_user_hierarchy.dim_crm_user_business_unit_id           AS dim_business_unit_id,
    dim_crm_user_hierarchy.dim_crm_user_sales_segment_id           AS dim_sales_segment_id,
    dim_crm_user_hierarchy.dim_crm_user_geo_id                     AS dim_geo_id,
    dim_crm_user_hierarchy.dim_crm_user_region_id                  AS dim_region_id,
    dim_crm_user_hierarchy.dim_crm_user_area_id                    AS dim_area_id,
    dim_crm_user_hierarchy.dim_crm_user_role_name_id               AS dim_role_name_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_1_id            AS dim_role_level_1_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_2_id            AS dim_role_level_2_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_3_id            AS dim_role_level_3_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_4_id            AS dim_role_level_4_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_5_id            AS dim_role_level_5_id,
    
    NULL                                                           AS email_hash,
    fct_crm_opportunity.new_logo_count,
    fct_crm_opportunity.net_arr
  FROM fct_crm_opportunity
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  WHERE dim_crm_opportunity_flags.fpa_master_bookings_flag = TRUE
)

, base_closed_deals AS (
  SELECT
    fct_crm_opportunity.close_date_id                         AS actual_date_id,
    fct_crm_opportunity.close_date::DATE                      AS actual_date,
    'Deals'                                                   AS sales_funnel_kpi_name,
    fct_crm_opportunity.dim_crm_opportunity_id,
    fct_crm_opportunity.dim_crm_account_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_crm_person_id,
    fct_crm_opportunity.dim_order_type_id,
    fct_crm_opportunity.dim_sales_qualified_source_id,

    fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk   AS dim_hierarchy_sk,
    dim_crm_user_hierarchy.dim_crm_user_business_unit_id           AS dim_business_unit_id,
    dim_crm_user_hierarchy.dim_crm_user_sales_segment_id           AS dim_sales_segment_id,
    dim_crm_user_hierarchy.dim_crm_user_geo_id                     AS dim_geo_id,
    dim_crm_user_hierarchy.dim_crm_user_region_id                  AS dim_region_id,
    dim_crm_user_hierarchy.dim_crm_user_area_id                    AS dim_area_id,
    dim_crm_user_hierarchy.dim_crm_user_role_name_id               AS dim_role_name_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_1_id            AS dim_role_level_1_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_2_id            AS dim_role_level_2_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_3_id            AS dim_role_level_3_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_4_id            AS dim_role_level_4_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_5_id            AS dim_role_level_5_id,

    NULL                                                           AS email_hash,
    fct_crm_opportunity.new_logo_count,
    fct_crm_opportunity.net_arr
  FROM fct_crm_opportunity
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  WHERE dim_crm_opportunity_flags.fpa_master_bookings_flag = TRUE
)

, base_new_logos AS (
  SELECT
    fct_crm_opportunity.close_date_id                         AS actual_date_id,
    fct_crm_opportunity.close_date::DATE                      AS actual_date,
    'New Logos'                                               AS sales_funnel_kpi_name,
    fct_crm_opportunity.dim_crm_opportunity_id,
    fct_crm_opportunity.dim_crm_account_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_crm_person_id,
    fct_crm_opportunity.dim_order_type_id,
    fct_crm_opportunity.dim_sales_qualified_source_id,

    fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk   AS dim_hierarchy_sk,
    dim_crm_user_hierarchy.dim_crm_user_business_unit_id           AS dim_business_unit_id,
    dim_crm_user_hierarchy.dim_crm_user_sales_segment_id           AS dim_sales_segment_id,
    dim_crm_user_hierarchy.dim_crm_user_geo_id                     AS dim_geo_id,
    dim_crm_user_hierarchy.dim_crm_user_region_id                  AS dim_region_id,
    dim_crm_user_hierarchy.dim_crm_user_area_id                    AS dim_area_id,
    dim_crm_user_hierarchy.dim_crm_user_role_name_id               AS dim_role_name_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_1_id            AS dim_role_level_1_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_2_id            AS dim_role_level_2_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_3_id            AS dim_role_level_3_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_4_id            AS dim_role_level_4_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_5_id            AS dim_role_level_5_id,

    NULL                                                           AS email_hash,
    fct_crm_opportunity.new_logo_count,
    fct_crm_opportunity.net_arr
  FROM fct_crm_opportunity
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  WHERE dim_crm_opportunity_flags.is_new_logo_first_order = TRUE
)

, base_saos AS (
  SELECT
    fct_crm_opportunity.sales_accepted_date_id                AS actual_date_id,
    fct_crm_opportunity.sales_accepted_date::DATE             AS actual_date,
    'Stage 1 Opportunities'                                   AS sales_funnel_kpi_name,
    fct_crm_opportunity.dim_crm_opportunity_id,
    fct_crm_opportunity.dim_crm_account_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_crm_person_id,
    fct_crm_opportunity.dim_order_type_id,
    fct_crm_opportunity.dim_sales_qualified_source_id,

    fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk   AS dim_hierarchy_sk,
    dim_crm_user_hierarchy.dim_crm_user_business_unit_id           AS dim_business_unit_id,
    dim_crm_user_hierarchy.dim_crm_user_sales_segment_id           AS dim_sales_segment_id,
    dim_crm_user_hierarchy.dim_crm_user_geo_id                     AS dim_geo_id,
    dim_crm_user_hierarchy.dim_crm_user_region_id                  AS dim_region_id,
    dim_crm_user_hierarchy.dim_crm_user_area_id                    AS dim_area_id,
    dim_crm_user_hierarchy.dim_crm_user_role_name_id               AS dim_role_name_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_1_id            AS dim_role_level_1_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_2_id            AS dim_role_level_2_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_3_id            AS dim_role_level_3_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_4_id            AS dim_role_level_4_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_5_id            AS dim_role_level_5_id,

    NULL                                                           AS email_hash,
    fct_crm_opportunity.new_logo_count,
    fct_crm_opportunity.net_arr
  FROM fct_crm_opportunity
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  WHERE dim_crm_opportunity_flags.is_sao = TRUE
)

, base_pipeline_created AS (
  SELECT
    fct_crm_opportunity.arr_created_date_id                   AS actual_date_id,
    fct_crm_opportunity.arr_created_date::DATE                AS actual_date,
    'Net ARR Pipeline Created'                                AS sales_funnel_kpi_name,
    fct_crm_opportunity.dim_crm_opportunity_id,
    fct_crm_opportunity.dim_crm_account_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_crm_person_id,
    fct_crm_opportunity.dim_order_type_id,
    fct_crm_opportunity.dim_sales_qualified_source_id,

    fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk   AS dim_hierarchy_sk,
    dim_crm_user_hierarchy.dim_crm_user_business_unit_id           AS dim_business_unit_id,
    dim_crm_user_hierarchy.dim_crm_user_sales_segment_id           AS dim_sales_segment_id,
    dim_crm_user_hierarchy.dim_crm_user_geo_id                     AS dim_geo_id,
    dim_crm_user_hierarchy.dim_crm_user_region_id                  AS dim_region_id,
    dim_crm_user_hierarchy.dim_crm_user_area_id                    AS dim_area_id,
    dim_crm_user_hierarchy.dim_crm_user_role_name_id               AS dim_role_name_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_1_id            AS dim_role_level_1_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_2_id            AS dim_role_level_2_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_3_id            AS dim_role_level_3_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_4_id            AS dim_role_level_4_id,
    dim_crm_user_hierarchy.dim_crm_user_role_level_5_id            AS dim_role_level_5_id,

    NULL                                                           AS email_hash,
    fct_crm_opportunity.new_logo_count,
    fct_crm_opportunity.net_arr
  FROM fct_crm_opportunity
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  WHERE dim_crm_opportunity_flags.is_net_arr_pipeline_created = TRUE
    AND fct_crm_opportunity.arr_created_date IS NOT NULL
)

, base_mqls AS (
  SELECT
    fct_crm_person.mql_date_first_pt_id                       AS actual_date_id,
    dim_date.date_actual                                      AS actual_date,
    'MQL'                                                     AS sales_funnel_kpi_name,
    {{ get_keyed_nulls('NULL') }}                             AS dim_crm_opportunity_id,
    fct_crm_person.dim_crm_account_id,
    fct_crm_person.dim_crm_person_id,
    first_order_key.dim_order_type_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_sales_qualified_source_id,
    fct_crm_person.dim_account_demographics_hierarchy_sk      AS dim_hierarchy_sk,
    {{ get_keyed_nulls('NULL') }}                             AS dim_business_unit_id,
    fct_crm_person.dim_account_demographics_sales_segment_id  AS dim_sales_segment_id,
    fct_crm_person.dim_account_demographics_geo_id            AS dim_geo_id,
    fct_crm_person.dim_account_demographics_region_id         AS dim_region_id,
    fct_crm_person.dim_account_demographics_area_id           AS dim_area_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_name_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_1_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_2_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_3_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_4_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_5_id,
    fct_crm_person.email_hash,
    NULL                                                      AS new_logo_count,
    NULL                                                      AS net_arr
  FROM fct_crm_person
  LEFT JOIN dim_date
    ON fct_crm_person.mql_date_first_pt_id = dim_date.date_id
  LEFT JOIN first_order_key
  WHERE fct_crm_person.mql_date_first_pt_id IS NOT NULL
)

, base_trials AS (
  SELECT
    fct_crm_person.created_date_pt_id                         AS actual_date_id,
    dim_date.date_actual                                      AS actual_date,
    'Trials'                                                  AS sales_funnel_kpi_name,
    {{ get_keyed_nulls('NULL') }}                             AS dim_crm_opportunity_id,
    fct_crm_person.dim_crm_account_id,
    fct_crm_person.dim_crm_person_id,
    first_order_key.dim_order_type_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_sales_qualified_source_id,
    fct_crm_person.dim_account_demographics_hierarchy_sk      AS dim_hierarchy_sk,
    {{ get_keyed_nulls('NULL') }}                             AS dim_business_unit_id,
    fct_crm_person.dim_account_demographics_sales_segment_id  AS dim_sales_segment_id,
    fct_crm_person.dim_account_demographics_geo_id            AS dim_geo_id,
    fct_crm_person.dim_account_demographics_region_id         AS dim_region_id,
    fct_crm_person.dim_account_demographics_area_id           AS dim_area_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_name_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_1_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_2_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_3_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_4_id,
    {{ get_keyed_nulls('NULL') }}                             AS dim_role_level_5_id,
    fct_crm_person.email_hash,
    NULL                                                      AS new_logo_count,
    NULL                                                      AS net_arr
  FROM fct_crm_person
  LEFT JOIN dim_date
    ON fct_crm_person.created_date_pt_id = dim_date.date_id
  LEFT JOIN first_order_key
  WHERE fct_crm_person.is_lead_source_trial = TRUE
)

, opportunity_base_metrics AS (
  -- Union all opportunity-based metrics with minimal fields
  SELECT 
    actual_date_id, 
    actual_date, 
    sales_funnel_kpi_name, 
    dim_crm_opportunity_id, 
    dim_crm_account_id, 
    dim_crm_person_id, 
    dim_order_type_id, 
    dim_sales_qualified_source_id, 
    email_hash, 
    new_logo_count, 
    net_arr
  FROM base_net_arr
  
  UNION ALL
  
  SELECT 
    actual_date_id, 
    actual_date, 
    sales_funnel_kpi_name, 
    dim_crm_opportunity_id, 
    dim_crm_account_id, 
    dim_crm_person_id, 
    dim_order_type_id, 
    dim_sales_qualified_source_id, 
    email_hash, 
    new_logo_count, 
    net_arr
  FROM base_closed_deals
  
  UNION ALL
  
  SELECT 
    actual_date_id, 
    actual_date, 
    sales_funnel_kpi_name, 
    dim_crm_opportunity_id, 
    dim_crm_account_id, 
    dim_crm_person_id, 
    dim_order_type_id, 
    dim_sales_qualified_source_id, 
    email_hash, 
    new_logo_count, 
    net_arr
  FROM base_new_logos
  
  UNION ALL
  
  SELECT 
    actual_date_id, 
    actual_date, 
    sales_funnel_kpi_name, 
    dim_crm_opportunity_id, 
    dim_crm_account_id, 
    dim_crm_person_id, 
    dim_order_type_id, 
    dim_sales_qualified_source_id, 
    email_hash, 
    new_logo_count, 
    net_arr
  FROM base_saos
  
  UNION ALL
  
  SELECT 
    actual_date_id, 
    actual_date, 
    sales_funnel_kpi_name, 
    dim_crm_opportunity_id, 
    dim_crm_account_id, 
    dim_crm_person_id, 
    dim_order_type_id, 
    dim_sales_qualified_source_id, 
    email_hash, 
    new_logo_count, 
    net_arr
  FROM base_pipeline_created
)

, opportunity_metrics_with_hierarchy AS (
  -- Add hierarchy fields to opportunity metrics
  SELECT
    opportunity_base_metrics.actual_date_id, 
    opportunity_base_metrics.actual_date, 
    opportunity_base_metrics.sales_funnel_kpi_name, 
    opportunity_base_metrics.dim_crm_opportunity_id, 
    opportunity_base_metrics.dim_crm_account_id, 
    opportunity_base_metrics.dim_crm_person_id, 
    opportunity_base_metrics.dim_order_type_id, 
    opportunity_base_metrics.dim_sales_qualified_source_id,
    
    -- Add hierarchy fields from the joined hierarchy_info
    hierarchy_info.dim_crm_current_account_set_hierarchy_sk AS dim_hierarchy_sk,
    hierarchy_info.dim_crm_current_account_set_business_unit_id AS dim_business_unit_id,
    hierarchy_info.dim_crm_current_account_set_sales_segment_id AS dim_sales_segment_id,
    hierarchy_info.dim_crm_current_account_set_geo_id AS dim_geo_id,
    hierarchy_info.dim_crm_current_account_set_region_id AS dim_region_id,
    hierarchy_info.dim_crm_current_account_set_area_id AS dim_area_id,
    hierarchy_info.dim_crm_current_account_set_role_name_id AS dim_role_name_id,
    hierarchy_info.dim_crm_current_account_set_role_level_1_id AS dim_role_level_1_id,
    hierarchy_info.dim_crm_current_account_set_role_level_2_id AS dim_role_level_2_id,
    hierarchy_info.dim_crm_current_account_set_role_level_3_id AS dim_role_level_3_id,
    hierarchy_info.dim_crm_current_account_set_role_level_4_id AS dim_role_level_4_id,
    hierarchy_info.dim_crm_current_account_set_role_level_5_id AS dim_role_level_5_id,
    
    opportunity_base_metrics.email_hash, 
    opportunity_base_metrics.new_logo_count, 
    opportunity_base_metrics.net_arr
  FROM opportunity_base_metrics
  LEFT JOIN opportunity_hierarchy_info AS hierarchy_info
    ON opportunity_base_metrics.dim_crm_opportunity_id = hierarchy_info.dim_crm_opportunity_id
)
  
, all_metrics AS (
  -- Combine opportunity metrics that now have hierarchy fields with person-based metrics
  SELECT * 
  FROM opportunity_metrics_with_hierarchy
  
  UNION ALL
  
  -- Include MQLs which already have their hierarchy fields from fct_crm_person
  SELECT *
  FROM base_mqls
  
  UNION ALL
  
  -- Include Trials which already have their hierarchy fields from fct_crm_person
  SELECT *
  FROM base_trials
),

final AS (

  SELECT
    {{ dbt_utils.generate_surrogate_key(['metrics.actual_date_id', 'metrics.sales_funnel_kpi_name', 'metrics.dim_crm_opportunity_id', 'metrics.dim_crm_person_id']) }} AS sales_funnel_actual_sk,
    {{ dbt_utils.generate_surrogate_key(['metrics.sales_funnel_kpi_name'])}} AS dim_sales_funnel_kpi_sk,
    metrics.actual_date_id,
    metrics.actual_date,
    metrics.sales_funnel_kpi_name,
    metrics.dim_crm_opportunity_id,
    metrics.dim_crm_account_id,
    metrics.dim_crm_person_id,
    metrics.dim_order_type_id,
    metrics.dim_sales_qualified_source_id,
    {{ get_keyed_nulls('metrics.dim_hierarchy_sk') }} AS dim_hierarchy_sk,
    metrics.dim_business_unit_id,
    metrics.dim_sales_segment_id,
    metrics.dim_geo_id,
    metrics.dim_region_id,
    metrics.dim_area_id,
    metrics.dim_role_name_id,
    metrics.dim_role_level_1_id,
    metrics.dim_role_level_2_id,
    metrics.dim_role_level_3_id,
    metrics.dim_role_level_4_id,
    metrics.dim_role_level_5_id,
    metrics.email_hash,
    metrics.new_logo_count,
    metrics.net_arr
  FROM all_metrics as metrics

)
SELECT *
FROM final
