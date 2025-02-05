{{ config(
    tags=["six_hourly"]
) }}


WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity',v=2)}}
    WHERE is_live = TRUE

), final AS (

  SELECT 

    -- Primary Key
    dim_crm_opportunity_id,  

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
    professional_services_value,
    edu_services_value,
    investment_services_value,

    -- Potential columns for a opportunity_product_category dimension, to be distinguished from line items
    product_category,
    product_details,
    products_purchased,
    intended_product_tier,

    -- Risk, loss and downgrades
    probability,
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
    crm_opp_owner_sales_segment_geo_region_area_stamped

    -- Technical Evaluation
    sa_tech_evaluation_close_status,
    sa_tech_evaluation_end_date,
    sa_tech_evaluation_start_date,
    technical_evaluation_date_id,
    primary_solution_architect,

    -- VSA fields
    vsa_readout,
    vsa_start_date,
    vsa_url,
    vsa_status,
    vsa_end_date

  FROM prep_crm_opportunity

)
SELECT *
FROM final
