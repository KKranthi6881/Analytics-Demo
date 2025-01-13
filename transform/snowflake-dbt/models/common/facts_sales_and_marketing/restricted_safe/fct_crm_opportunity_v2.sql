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
    LIMIT 100

), final_opportunities AS (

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
    sfdc_opportunity.dim_crm_account_id,
    sfdc_opportunity.merged_opportunity_id                      AS merged_crm_opportunity_id,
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
    {{ dbt_utils.generate_surrogate_key(['dr_deal_id','partner_account','fulfillment_partner','dr_status','partner_initiated_opportunity','aggregate_partner','dr_partner_engagement','dr_partner_deal_type','partner_account_partner_track','resale_partner_track','calculated_partner_track','partner_discount','resale_partner_name','cp_partner','influence_partner','platform_partner','fulfillment_partner_account_name','is_focus_partner','partner_track','partner_discount_calc','fulfillment_partner_partner_track','partner_account_account_name','partner_margin_percentage']) }} AS dim_partner_deal_sk,
    {{ dbt_utils.generate_surrogate_key(['cp_partner','cp_paper_process','cp_help','cp_review_notes','cp_use_cases','cp_champion','cp_close_plan','cp_decision_criteria','cp_decision_process','cp_economic_buyer','cp_identify_pain','cp_metrics','cp_risks','cp_value_driver','cp_why_do_anything_at_all','cp_why_gitlab','cp_why_now','cp_score']) }} AS dim_crm_command_plan_sk,
    {{ dbt_utils.generate_surrogate_key(['is_won','valid_deal_count','is_closed','is_edu_oss','is_ps_opp','is_sao','is_win_rate_calc','is_net_arr_pipeline_created','is_net_arr_closed_deal','is_new_logo_first_order','is_closed_won','is_web_portal_purchase','is_stage_1_plus','is_stage_3_plus','is_stage_4_plus','is_lost','is_open','is_active','is_risky','is_credit','is_renewal','is_refund','is_deleted','is_duplicate','is_excluded_from_pipeline_created','is_contract_reset','is_comp_new_logo_override','is_eligible_open_pipeline','is_eligible_asp_analysis','is_eligible_age_analysis','is_eligible_churn_contraction','is_booked_net_arr','is_downgrade','critical_deal_flag','is_abm_tier_sao','is_abm_tier_closed_won']) }} AS dim_crm_opportunity_flags_sk,

    -- General Descriptive Information
    invoice_number,
    next_steps,

    -- Key Process Dates
    created_date_id,
    sales_accepted_date_id,
    sales_qualified_date_id,
    close_date_id,
    arr_created_date_id,
    last_activity_date_id,
    sales_last_activity_date_id,
    technical_evaluation_date_id,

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

    -- Subscription Dates
    subscription_start_date_id,
    subscription_end_date_id,

    -- Stage Duration Metrics
    days_in_0_pending_acceptance,
    days_in_1_discovery,
    days_in_2_scoping,
    days_in_3_technical_evaluation,
    days_in_4_proposal,
    days_in_5_negotiating,
    days_in_stage,
    cycle_time_in_days,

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

    -- Pipeline ARR
    open_1plus_net_arr,
    open_3plus_net_arr,
    open_4plus_net_arr,
    booked_net_arr,
    positive_open_net_arr,
    positive_booked_net_arr,
    closed_net_arr,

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
    override_arr_basis_clari,

    -- Special Case ARR
    created_and_won_same_quarter_net_arr

  FROM sfdc_opportunity


)
SELECT *
FROM final_opportunities
