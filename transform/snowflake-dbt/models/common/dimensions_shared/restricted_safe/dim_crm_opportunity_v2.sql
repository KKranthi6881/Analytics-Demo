{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('prep_crm_user_hierarchy', 'prep_crm_user_hierarchy'),
    ('prep_base_prospect_fy25', 'prep_base_prospect_fy25')
]) }},

 prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = TRUE

), 

prep_crm_account AS (

  SELECT 
    dim_crm_account_id, 
    is_base_prospect_account
  FROM {{ ref('prep_crm_account') }}

),

distinct_values AS (

  SELECT DISTINCT
    -- Primary Key
    dim_crm_opportunity_id,  

    -- Surrogate Keys
    dim_crm_account_id,
    dim_crm_current_account_set_hierarchy_sk,

    -- General Information
    opportunity_name,
    forecast_category_name,
    user_segment,
    order_type,
    order_type_current,
    opportunity_category,
    tam_notes,
    payment_schedule,
    opportunity_term,
    growth_type,
    deployment_preference,
    sqs_bucket_engagement,
    record_type_name,
    qsr_notes,
    qsr_status,
    startup_type,
    next_steps,
    competitors,
    solutions_to_be_replaced,
    edu_services_value,
    investment_services_value,
    primary_solution_architect,

    -- Product info, to be distinguished from line items
    product_category,
    product_details,
    products_purchased,
    intended_product_tier,
    revenue_play,

    -- Risk, loss and downgrades
    opportunity_health,
    risk_type,
    risk_reasons,
    manager_confidence,
    reason_for_loss,
    reason_for_loss_details,
    reason_for_loss_staged,
    reason_for_loss_calc,
    downgrade_reason,
    downgrade_details,
    churn_contraction_type,
    churn_contraction_net_arr_bucket,

    -- Renewal fields
    auto_renewal_status,
    renewal_risk_category,
    renewal_swing_arr,
    renewal_manager, 
    renewal_forecast_health,

    -- Reporting segments
    sales_segment,
    parent_crm_account_geo,
    crm_account_owner_sales_segment,
    crm_account_owner_geo,
    crm_account_owner_region,
    crm_account_owner_area,
    crm_account_owner_sales_segment_geo_region_area,

    crm_account_owner_role,
    crm_account_owner_role_level_1,
    crm_account_owner_role_level_2,
    crm_account_owner_role_level_3,
    crm_account_owner_role_level_4,
    crm_account_owner_role_level_5,
    crm_account_owner_title,

    opportunity_owner_user_segment,
    opportunity_owner_role,
    opportunity_owner_manager,
    opportunity_owner_department,
    opportunity_owner_title,
    opportunity_account_owner_role,   
    
    crm_opp_owner_role_level_1,
    crm_opp_owner_role_level_2,
    crm_opp_owner_role_level_3,
    crm_opp_owner_role_level_4,
    crm_opp_owner_role_level_5,

    -- Opportunity Owner Stamped fields at date of Sales Accepted Opportunity
    crm_opp_owner_stamped_name,
    crm_account_owner_stamped_name,
    sao_crm_opp_owner_sales_segment_stamped,
    sao_crm_opp_owner_sales_segment_stamped_grouped,
    sao_crm_opp_owner_geo_stamped,
    sao_crm_opp_owner_region_stamped,
    sao_crm_opp_owner_area_stamped,
    sao_crm_opp_owner_segment_region_stamped_grouped,
    sao_crm_opp_owner_sales_segment_geo_region_area_stamped,
    crm_opp_owner_user_role_type_stamped,
    crm_opp_owner_sales_segment_geo_region_area_stamped,

    -- VSA fields
    vsa_readout,
    vsa_start_date,
    vsa_url,
    vsa_status,
    vsa_end_date,

    -- Base segmentation fields
    close_fiscal_year

  FROM prep_crm_opportunity

),

base_segmentation AS (
  SELECT 
    distinct_values.*,
    prep_base_prospect_fy25.is_base_prospect_opportunity_fy25,

    /*    
    BASE segmentation 
    1. Close FY24 or older: if crm_user_region = BASE  --> 'BASE - OTHER' 
    2. Close FY25: 
      - if calculated_base_prospect_region_fy25 = BASE --> 'BASE' 
      - if crm_user_region = 'BASE' --> 'BASE - OTHER'
    3. Close FY26+: crm_user_region
    */
    CASE
      WHEN distinct_values.close_fiscal_year <= 2024 
          AND prep_crm_user_hierarchy.crm_user_region = 'BASE'
          THEN 'BASE - OTHER'
      WHEN distinct_values.close_fiscal_year = 2025
          THEN CASE 
              WHEN prep_base_prospect_fy25.calculated_base_prospect_region_fy25 = 'BASE'
                  THEN 'BASE'
              WHEN prep_crm_user_hierarchy.crm_user_region = 'BASE'
                  THEN 'BASE - OTHER'
              ELSE prep_crm_user_hierarchy.crm_user_region
          END
      WHEN distinct_values.close_fiscal_year >= 2026
          THEN prep_crm_user_hierarchy.crm_user_region
      ELSE prep_crm_user_hierarchy.crm_user_region
    END                                                                        AS calculated_base_prospect_region,

    CASE
      WHEN distinct_values.close_fiscal_year <= 2025
          AND prep_crm_user_hierarchy.crm_user_geo IN ('AMER', 'EMEA', 'APJ')
          THEN TRUE
      WHEN distinct_values.close_fiscal_year >= 2026
          AND (prep_crm_user_hierarchy.crm_user_geo IN ('AMER', 'EMEA', 'APJ') 
            OR prep_crm_user_hierarchy.crm_user_role_level_2 = 'SMB_BASE')
          THEN TRUE
      ELSE FALSE
    END                                                                        AS is_mid_market_plus,

    CASE
      WHEN distinct_values.close_fiscal_year <= 2024
          AND prep_crm_user_hierarchy.crm_user_geo IN ('AMER', 'EMEA', 'APJ')
          THEN TRUE
      WHEN distinct_values.close_fiscal_year >= 2025
          AND (prep_crm_user_hierarchy.crm_user_geo != 'SMB'
          OR calculated_base_prospect_region = 'BASE')
        THEN TRUE
      ELSE FALSE
    END                                                                        AS is_mid_market_plus_calculated,

    -- base_prospect_report_segment will be deprecated once downstream dependencies are resolved.
    -- We acknowledge that the calculation below is erroneous (result of removing IT spend and other firmographics from the calculation).
    CASE
      -- Base prospect accounts may have old closed lost opps, or old churned customers 
      -- with associated opps. Those are not base.
      WHEN distinct_values.close_fiscal_year < 2026
        OR distinct_values.close_fiscal_year IS NULL
        THEN prep_crm_user_hierarchy.crm_user_sales_segment
      -- base segments are only built on smb or null report segments, and in FY26
      WHEN prep_crm_user_hierarchy.crm_user_sales_segment != 'SMB' 
        AND prep_crm_user_hierarchy.crm_user_sales_segment IS NOT NULL
        THEN prep_crm_user_hierarchy.crm_user_sales_segment
      WHEN (prep_crm_user_hierarchy.crm_user_sales_segment = 'SMB'
        OR prep_crm_user_hierarchy.crm_user_sales_segment IS NULL)
        AND prep_crm_account.is_base_prospect_account = TRUE
        AND distinct_values.close_fiscal_year >= 2026
        THEN 'BASE - LARGE'
      WHEN (prep_crm_user_hierarchy.crm_user_sales_segment = 'SMB'
        OR prep_crm_user_hierarchy.crm_user_sales_segment IS NULL)
        AND prep_crm_account.is_base_prospect_account = TRUE
        AND distinct_values.close_fiscal_year >= 2026
        THEN 'BASE - MID-MARKET'
      -- if the base prospect box is not true (F/Null), 
      -- then FY26 opps need to go into SMB - minus base
      WHEN prep_crm_user_hierarchy.crm_user_sales_segment = 'SMB' 
        AND (prep_crm_account.is_base_prospect_account = FALSE
          OR prep_crm_account.is_base_prospect_account IS NULL)
        AND distinct_values.close_fiscal_year >= 2026
        THEN 'SMB - MINUS BASE' END                                            AS base_prospect_report_segment

  FROM distinct_values
  LEFT JOIN prep_crm_user_hierarchy
    ON distinct_values.dim_crm_current_account_set_hierarchy_sk = prep_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  LEFT JOIN prep_crm_account
    ON distinct_values.dim_crm_account_id = prep_crm_account.dim_crm_account_id
  LEFT JOIN prep_base_prospect_fy25
    ON distinct_values.dim_crm_opportunity_id = prep_base_prospect_fy25.dim_crm_opportunity_id
),

final AS (

  SELECT
    -- Primary Key
    dim_crm_opportunity_id,  

    -- Surrogate Keys
    dim_crm_account_id,
    dim_crm_current_account_set_hierarchy_sk,

    -- General Information
    opportunity_name,
    forecast_category_name,
    user_segment,
    order_type,
    order_type_current,
    opportunity_category,
    tam_notes,
    payment_schedule,
    opportunity_term,
    growth_type,
    deployment_preference,
    sqs_bucket_engagement,
    record_type_name,
    qsr_notes,
    qsr_status,
    startup_type,
    next_steps,
    competitors,
    solutions_to_be_replaced,
    edu_services_value,
    investment_services_value,
    primary_solution_architect,

    -- Product info, to be distinguished from line items
    product_category,
    product_details,
    products_purchased,
    intended_product_tier,
    revenue_play, 

    -- Risk, loss and downgrades
    opportunity_health,
    risk_type,
    risk_reasons,
    manager_confidence,
    reason_for_loss,
    reason_for_loss_details,
    reason_for_loss_staged,
    reason_for_loss_calc,
    downgrade_reason,
    downgrade_details,
    churn_contraction_type,
    churn_contraction_net_arr_bucket,

    -- Renewal fields
    auto_renewal_status,
    renewal_risk_category,
    renewal_swing_arr,
    renewal_manager, 
    renewal_forecast_health,

    -- Reporting segments
    sales_segment,
    parent_crm_account_geo,
    crm_account_owner_sales_segment,
    crm_account_owner_geo,
    crm_account_owner_region,
    crm_account_owner_area,
    crm_account_owner_sales_segment_geo_region_area,

    crm_account_owner_role,
    crm_account_owner_role_level_1,
    crm_account_owner_role_level_2,
    crm_account_owner_role_level_3,
    crm_account_owner_role_level_4,
    crm_account_owner_role_level_5,
    crm_account_owner_title,

    opportunity_owner_user_segment,
    opportunity_owner_role,
    opportunity_owner_manager,
    opportunity_owner_department,
    opportunity_owner_title,
    opportunity_account_owner_role,   
    
    crm_opp_owner_role_level_1,
    crm_opp_owner_role_level_2,
    crm_opp_owner_role_level_3,
    crm_opp_owner_role_level_4,
    crm_opp_owner_role_level_5,

    -- Opportunity Owner Stamped fields at date of Sales Accepted Opportunity
    crm_opp_owner_stamped_name,
    crm_account_owner_stamped_name,
    sao_crm_opp_owner_sales_segment_stamped,
    sao_crm_opp_owner_sales_segment_stamped_grouped,
    sao_crm_opp_owner_geo_stamped,
    sao_crm_opp_owner_region_stamped,
    sao_crm_opp_owner_area_stamped,
    sao_crm_opp_owner_segment_region_stamped_grouped,
    sao_crm_opp_owner_sales_segment_geo_region_area_stamped,
    crm_opp_owner_user_role_type_stamped,
    crm_opp_owner_sales_segment_geo_region_area_stamped,

    -- VSA fields
    vsa_readout,
    vsa_start_date,
    vsa_url,
    vsa_status,
    vsa_end_date,

    -- Base segmentation
    is_base_prospect_opportunity_fy25,
    is_mid_market_plus,
    is_mid_market_plus_calculated,
    calculated_base_prospect_region,
    base_prospect_report_segment
  FROM base_segmentation
)

SELECT * 
FROM final
