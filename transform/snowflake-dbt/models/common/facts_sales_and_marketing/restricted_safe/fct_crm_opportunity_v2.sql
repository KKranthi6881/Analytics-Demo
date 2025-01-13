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
      -- Primary Key
      sfdc_opportunity.dim_crm_opportunity_id AS opportunity_id,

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
      {{ dbt_utils.generate_surrogate_key([ 'dr_deal_id','partner_account','fulfillment_partner','dr_status','partner_initiated_opportunity','aggregate_partner','dr_partner_engagement','dr_partner_deal_type','partner_account_partner_track','resale_partner_track','calculated_partner_track','partner_discount','resale_partner_name','cp_partner','influence_partner','platform_partner','fulfillment_partner_account_name','is_focus_partner','partner_track','partner_discount_calc','fulfillment_partner_partner_track','partner_account_account_name','partner_margin_percentage' ]) }} AS dim_partner_deal_sk,
      {{ dbt_utils.generate_surrogate_key([ 'cp_partner','cp_paper_process','cp_help','cp_review_notes','cp_use_cases','cp_champion','cp_close_plan','cp_decision_criteria','cp_decision_process','cp_economic_buyer','cp_identify_pain','cp_metrics','cp_risks','cp_value_driver','cp_why_do_anything_at_all','cp_why_gitlab','cp_why_now','cp_score']) }} AS dim_crm_command_plan_sk,
      {{ dbt_utils.generate_surrogate_key(['is_won', 'valid_deal_count', 'is_closed', 'is_edu_oss', 'is_ps_opp', 'is_sao', 'is_win_rate_calc', 'is_net_arr_pipeline_created', 'is_net_arr_closed_deal', 'is_new_logo_first_order', 'is_closed_won', 'is_web_portal_purchase', 'is_stage_1_plus', 'is_stage_3_plus', 'is_stage_4_plus', 'is_lost', 'is_open', 'is_active', 'is_risky', 'is_credit', 'is_renewal', 'is_refund', 'is_deleted', 'is_duplicate', 'is_excluded_from_pipeline_created', 'is_contract_reset', 'is_comp_new_logo_override', 'is_eligible_open_pipeline', 'is_eligible_asp_analysis', 'is_eligible_age_analysis', 'is_eligible_churn_contraction', 'is_booked_net_arr', 'is_downgrade', 'critical_deal_flag', 'is_abm_tier_sao', 'is_abm_tier_closed_won']) }} AS dim_crm_opportunity_flags_sk,
      
      -- Descriptive columns
      sfdc_opportunity.invoice_number                                           AS invoice_number,
      sfdc_opportunity.next_steps                                               AS next_steps,

      -- Dates
      sfdc_opportunity.created_date_id,
      sfdc_opportunity.sales_accepted_date_id,
      sfdc_opportunity.close_date_id,
      sfdc_opportunity.arr_created_date_id,
      sfdc_opportunity.stage_0_pending_acceptance_date_id,
      sfdc_opportunity.stage_1_discovery_date_id,
      sfdc_opportunity.stage_2_scoping_date_id,
      sfdc_opportunity.stage_3_technical_evaluation_date_id,
      sfdc_opportunity.stage_4_proposal_date_id,
      sfdc_opportunity.stage_5_negotiating_date_id,
      sfdc_opportunity.stage_6_awaiting_signature_date_id,
      sfdc_opportunity.stage_6_closed_won_date_id,
      sfdc_opportunity.stage_6_closed_lost_date_id,
      sfdc_opportunity.subscription_start_date_id,
      sfdc_opportunity.subscription_end_date_id,
      sfdc_opportunity.sales_qualified_date_id,
      sfdc_opportunity.last_activity_date_id,
      sfdc_opportunity.sales_last_activity_date_id,
      sfdc_opportunity.technical_evaluation_date_id,

      -- Days in stages
      sfdc_opportunity.days_in_0_pending_acceptance,
      sfdc_opportunity.days_in_1_discovery,
      sfdc_opportunity.days_in_2_scoping,
      sfdc_opportunity.days_in_3_technical_evaluation,
      sfdc_opportunity.days_in_4_proposal,
      sfdc_opportunity.days_in_5_negotiating,
      -- Additive fields
      sfdc_opportunity.arr_basis,
      sfdc_opportunity.incremental_acv                                          AS iacv,
      sfdc_opportunity.net_incremental_acv                                      AS net_iacv,
      sfdc_opportunity.opportunity_based_iacv_to_net_arr_ratio,
      sfdc_opportunity.segment_order_type_iacv_to_net_arr_ratio,
      sfdc_opportunity.calculated_from_ratio_net_arr,
      sfdc_opportunity.net_arr,
      sfdc_opportunity.net_arr_stage_1,
      sfdc_opportunity.xdr_net_arr_stage_1,
      sfdc_opportunity.xdr_net_arr_stage_3,
      sfdc_opportunity.enterprise_agile_planning_net_arr,
      sfdc_opportunity.duo_net_arr,
      sfdc_opportunity.raw_net_arr,
      sfdc_opportunity.created_and_won_same_quarter_net_arr,
      sfdc_opportunity.new_logo_count,
      sfdc_opportunity.amount,
      sfdc_opportunity.open_1plus_deal_count,
      sfdc_opportunity.open_3plus_deal_count,
      sfdc_opportunity.open_4plus_deal_count,
      sfdc_opportunity.booked_deal_count,
      sfdc_opportunity.churned_contraction_deal_count,
      sfdc_opportunity.open_1plus_net_arr,
      sfdc_opportunity.open_3plus_net_arr,
      sfdc_opportunity.open_4plus_net_arr,
      sfdc_opportunity.booked_net_arr,
      sfdc_opportunity.churned_contraction_net_arr,
      sfdc_opportunity.calculated_deal_count,
      sfdc_opportunity.booked_churned_contraction_deal_count,
      sfdc_opportunity.booked_churned_contraction_net_arr,
      sfdc_opportunity.arr,
      sfdc_opportunity.recurring_amount,
      sfdc_opportunity.true_up_amount,
      sfdc_opportunity.proserv_amount,
      sfdc_opportunity.other_non_recurring_amount,
      sfdc_opportunity.renewal_amount,
      sfdc_opportunity.total_contract_value,
      sfdc_opportunity.days_in_stage,
      sfdc_opportunity.vsa_start_date_net_arr,
      sfdc_opportunity.won_arr_basis_for_clari,
      sfdc_opportunity.arr_basis_for_clari,
      sfdc_opportunity.forecasted_churn_for_clari,
      sfdc_opportunity.override_arr_basis_clari,
      sfdc_opportunity.cycle_time_in_days,
      sfdc_opportunity.created_arr,
      sfdc_opportunity.closed_won_opps,
      sfdc_opportunity.closed_opps,
      sfdc_opportunity.created_deals,
      sfdc_opportunity.positive_booked_deal_count,
      sfdc_opportunity.positive_booked_net_arr,
      sfdc_opportunity.positive_open_deal_count,
      sfdc_opportunity.positive_open_net_arr,
      sfdc_opportunity.closed_deals,
      sfdc_opportunity.closed_net_arr
    FROM sfdc_opportunity

)
SELECT *
FROM final_opportunities
