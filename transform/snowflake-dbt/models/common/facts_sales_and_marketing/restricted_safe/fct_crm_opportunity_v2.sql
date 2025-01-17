{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
      ('prep_crm_opportunity', 'prep_crm_opportunity')
]) }}

, sfdc_opportunity AS (

    SELECT *
    FROM prep_crm_opportunity
    WHERE is_live = 1
    limit 100

), final AS (

  SELECT 

      -- Foreign Keys
      sfdc_opportunity.dim_crm_account_id,
      sfdc_opportunity.merged_opportunity_id                                    AS merged_crm_opportunity_id,
      sfdc_opportunity.dim_crm_account_id,
      sfdc_opportunity.dim_parent_crm_account_id,
      sfdc_opportunity.dim_crm_person_id,
      sfdc_opportunity.sfdc_contact_id,
      sfdc_opportunity.record_type_id,
      sfdc_opportunity.dim_crm_user_id,
      sfdc_opportunity.dim_parent_crm_opportunity_id,
      sfdc_opportunity.duplicate_opportunity_id,
      sfdc_opportunity.ssp_id,
      sfdc_opportunity.dim_crm_current_account_set_hierarchy_sk,


      
      {{ dbt_utils.generate_surrogate_key(['sfdc_opportunity.cp_why_now', 'sfdc_opportunity.cp_why_do_anything_at_all', 'sfdc_opportunity.cp_close_plan', 'sfdc_opportunity.cp_identify_pain', 'sfdc_opportunity.cp_decision_criteria', 'sfdc_opportunity.cp_metrics', 'sfdc_opportunity.cp_help', 'sfdc_opportunity.cp_score']) }} AS dim_crm_command_plan_sk,
      {{ dbt_utils.generate_surrogate_key(['sfdc_opportunity.dr_deal_id', 'sfdc_opportunity.fulfillment_partner', 'sfdc_opportunity.partner_account', 'sfdc_opportunity.partner_margin_percentage', 'partner_discount_calc', 'sfdc_opportunity.dr_status']) }} AS dim_partner_deal_sk,
      {{ dbt_utils.generate_surrogate_key(['sfdc_opportunity.dim_crm_user_id', 'sfdc_opportunity.crm_business_dev_rep_id', 'sfdc_opportunity.crm_sales_dev_rep_id', 'sfdc_opportunity.opportunity_owner_role']) }} AS dim_crm_opportunity_owner_sk, -- TBD if other columns required for unique values

      -- Descriptive columns
      sfdc_opportunity.invoice_number                                           AS invoice_number,
      sfdc_opportunity.next_steps                                               AS next_steps,

    -- Foreign Keys
    merged_opportunity_id                    AS merged_crm_opportunity_id,
    dim_parent_crm_opportunity_id,
    duplicate_opportunity_id,
    dim_crm_account_id,
    dim_parent_crm_account_id,
    dim_crm_user_id,
    dim_crm_person_id,
    sfdc_contact_id,
    crm_sales_dev_rep_id,
    crm_business_dev_rep_id,
    record_type_id,
    ssp_id,
    dim_crm_current_account_set_hierarchy_sk,
    contract_reset_opportunity_id,
    {{ dbt_utils.generate_surrogate_key(['cp_partner','cp_paper_process','cp_help','cp_review_notes','cp_use_cases','cp_champion','cp_close_plan','cp_decision_criteria','cp_decision_process','cp_economic_buyer','cp_identify_pain','cp_metrics','cp_risks','cp_value_driver','cp_why_do_anything_at_all','cp_why_gitlab','cp_why_now','cp_score']) }} AS dim_crm_command_plan_sk,
    {{ dbt_utils.generate_surrogate_key(['is_won', 'valid_deal_count', 'is_closed', 'is_edu_oss', 'is_ps_opp', 'is_sao', 'is_win_rate_calc', 'is_net_arr_pipeline_created', 'is_net_arr_closed_deal', 'is_new_logo_first_order', 'is_closed_won', 'is_web_portal_purchase', 'is_stage_1_plus', 'is_stage_3_plus', 'is_stage_4_plus', 'is_lost', 'is_open', 'is_active', 'is_risky', 'is_credit', 'is_renewal', 'is_refund', 'is_deleted', 'is_duplicate', 'is_excluded_from_pipeline_created', 'is_contract_reset', 'is_comp_new_logo_override', 'is_eligible_open_pipeline', 'is_eligible_asp_analysis', 'is_eligible_age_analysis', 'is_eligible_churn_contraction', 'is_booked_net_arr', 'is_downgrade', 'critical_deal_flag', 'is_abm_tier_sao', 'is_abm_tier_closed_won', 'competitors_other_flag', 'competitors_gitlab_core_flag', 'competitors_none_flag', 'competitors_github_enterprise_flag', 'competitors_bitbucket_server_flag', 'competitors_unknown_flag', 'competitors_github_flag', 'competitors_gitlab_flag', 'competitors_jenkins_flag', 'competitors_azure_devops_flag', 'competitors_svn_flag', 'competitors_bitbucket_flag', 'competitors_atlassian_flag', 'competitors_perforce_flag', 'competitors_visual_studio_flag', 'competitors_azure_flag', 'competitors_amazon_code_commit_flag', 'competitors_circleci_flag', 'competitors_bamboo_flag', 'competitors_aws_flag']) }} AS dim_crm_opportunity_flags_sk,
    {{ dbt_utils.generate_surrogate_key(['crm_opp_owner_stamped_name', 'crm_account_owner_stamped_name', 'sao_crm_opp_owner_sales_segment_stamped', 'sao_crm_opp_owner_sales_segment_stamped_grouped', 'sao_crm_opp_owner_geo_stamped', 'sao_crm_opp_owner_region_stamped', 'sao_crm_opp_owner_area_stamped', 'sao_crm_opp_owner_segment_region_stamped_grouped', 'sao_crm_opp_owner_sales_segment_geo_region_area_stamped', 'crm_opp_owner_user_role_type_stamped', 'crm_opp_owner_sales_segment_geo_region_area_stamped']) }} AS dim_crm_opportunity_owner_stamped_at_sao_sk,
    {{ dbt_utils.generate_surrogate_key(['deal_path', 'opportunity_deal_size', 'deal_category', 'deal_group', 'deal_size', 'calculated_deal_size', 'deal_path_engagement', 'critical_deal_flag']) }} AS dim_crm_opportunity_deal_sk,
    {{ dbt_utils.generate_surrogate_key(['primary_campaign_source_id','generated_source', 'lead_source', 'net_new_source_categories', 'sales_qualified_source', 'sales_qualified_source_grouped', 'sales_path', 'sales_type', 'subscription_type', 'source_buckets', 'opportunity_development_representative', 'sdr_or_bdr', 'iqm_submitted_by_role', 'sdr_pipeline_contribution']) }} AS dim_crm_opportunity_source_and_path_sk,

    -- General Information
    opportunity_name,
    invoice_number,
    forecast_category_name,
    probability,
    professional_services_value,
    edu_services_value,
    investment_services_value,
    solutions_to_be_replaced,
    user_segment,
    order_type,
    order_type_current,
    opportunity_category,
    opportunity_health,
    tam_notes,
    churn_contraction_type,
    churn_contraction_net_arr_bucket,
    payment_schedule,
    opportunity_term,
    growth_type,
    deployment_preference,
    stage_name,
    stage_name_3plus,
    stage_name_4plus,
    stage_category,
    sqs_bucket_engagement,
    quote_start_date,
    record_type_name,
    qsr_notes,
    qsr_status,
    startup_type,
    next_steps,
    competitors,

    -- Potential columns for a opportunity_product_category dimension, to be distinguished from line items
    product_category,
    product_details,
    products_purchased,
    intended_product_tier,

    -- Risk, loss and downgrades
    risk_type,
    risk_reasons,
    manager_confidence,
    reason_for_loss,
    reason_for_loss_details,
    reason_for_loss_staged,
    reason_for_loss_calc,
    downgrade_reason,
    downgrade_details,

    -- Renewal fields
    auto_renewal_status,
    renewal_risk_category,
    renewal_swing_arr,
    renewal_manager, 
    renewal_forecast_health,

    -- Technical Evaluation
    sa_tech_evaluation_close_status,
    sa_tech_evaluation_end_date,
    sa_tech_evaluation_start_date,
    technical_evaluation_date_id,
    primary_solution_architect,
 
     -- Partner fields 
    dr_partner_deal_type,
    dr_partner_engagement,
    aggregate_partner,
    resale_partner_name,
    partner_initiated_opportunity,
    calculated_partner_track,

    -- VSA fields
    vsa_readout,
    vsa_start_date,
    vsa_url,
    vsa_status,
    vsa_end_date,

    -- Key Process Dates
    created_date_id,
    sales_accepted_date_id,
    sales_qualified_date_id,
    close_date_id,
    arr_created_date_id,
    last_activity_date_id,
    sales_last_activity_date_id,
    subscription_start_date_id,
    subscription_end_date_id,

    -- Stage Progression Dates
    stage_0_pending_acceptance_date_id,
    stage_1_discovery_date_id,
    stage_2_scoping_date_id,
    stage_3_technical_evaluation_date_id,
    stage_4_proposal_date_id,
    stage_5_negotiating_date_id,
    stage_6_awaiting_signature_date_id,
    stage_6_closed_won_date_id,
    stage_6_closed_lost_date_id,

    -- Stage Duration Metrics
    days_in_0_pending_acceptance,
    days_in_1_discovery,
    days_in_2_scoping,
    days_in_3_technical_evaluation,
    days_in_4_proposal,
    days_in_5_negotiating,
    days_in_stage,
    cycle_time_in_days,


    -- PTC related fields
    ptc_predicted_arr,
    ptc_predicted_renewal_risk_category,

    -- Financial Amounts
    amount,
    recurring_amount,
    true_up_amount,
    proserv_amount,
    other_non_recurring_amount,
    renewal_amount,
    total_contract_value,

    -- ARR Metrics
    arr,
    arr_basis,
    created_arr,
    raw_net_arr,
    net_arr,
    net_arr_stage_1,
    enterprise_agile_planning_net_arr,
    duo_net_arr,
    vsa_start_date_net_arr,
    open_1plus_net_arr,
    open_3plus_net_arr,
    open_4plus_net_arr,
    booked_net_arr,
    positive_open_net_arr,
    positive_booked_net_arr,
    closed_net_arr,
    created_and_won_same_quarter_net_arr,

    -- Deal & Logo Counts
    new_logo_count,
    calculated_deal_count,
    open_1plus_deal_count,
    open_3plus_deal_count,
    open_4plus_deal_count,
    booked_deal_count,
    positive_booked_deal_count,
    positive_open_deal_count,
    closed_deals,
    closed_won_opps,
    closed_opps,
    created_deals,

    -- Churn AND Contraction Metrics
    churned_contraction_deal_count,
    churned_contraction_net_arr,
    booked_churned_contraction_deal_count,
    booked_churned_contraction_net_arr,
    forecasted_churn_for_clari,

    -- Incremental AND Ratio Metrics
    incremental_acv                           AS iacv,
    net_incremental_acv                       AS net_iacv,
    opportunity_based_iacv_to_net_arr_ratio,
    segment_order_type_iacv_to_net_arr_ratio,
    calculated_from_ratio_net_arr,

    -- XDR Specific Metrics
    xdr_net_arr_stage_1,
    xdr_net_arr_stage_3,

    -- Clari Specific Fields
    won_arr_basis_for_clari,
    arr_basis_for_clari,
    override_arr_basis_clari  

  FROM sfdc_opportunity

)
SELECT *
FROM final
