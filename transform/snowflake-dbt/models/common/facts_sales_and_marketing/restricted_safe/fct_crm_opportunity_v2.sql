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

      -- TO DO: decide grain https://handbook.gitlab.com/handbook/enterprise-data/platform/edw/#keys-for-fact-tables
        -- perhaps this is the state that the opportunity is in 

      sfdc_opportunity.dim_crm_opportunity_id        AS opportunity_id, -- or opportunity_pk based on new naming convention?

      -- Foreign Keys

      -- TO DO: investigate where to use get_keyed_nulls macro

      sfdc_opportunity.dim_crm_account_id, 
      sfdc_opportunity.merged_opportunity_id         AS merged_crm_opportunity_id,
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

      -- in the section below we create the foreign keys used to join on the respective dimensions (which use the same columns to create their keys)
      {{ dbt_utils.generate_surrogate_key(['sfdc_opportunity.cp_why_now', 'sfdc_opportunity.cp_why_do_anything_at_all', 'sfdc_opportunity.cp_close_plan', 'sfdc_opportunity.cp_identify_pain', 'sfdc_opportunity.cp_decision_criteria', 'sfdc_opportunity.cp_metrics', 'sfdc_opportunity.cp_help', 'sfdc_opportunity.cp_score']) }} AS dim_crm_command_plan_sk,
      {{ dbt_utils.generate_surrogate_key(['sfdc_opportunity.dr_deal_id', 'sfdc_opportunity.fulfillment_partner', 'sfdc_opportunity.partner_account', 'sfdc_opportunity.partner_margin_percentage', 'partner_discount_calc', 'sfdc_opportunity.dr_status']) }} AS dim_partner_deal_sk,
      {{ dbt_utils.generate_surrogate_key(['sfdc_opportunity.dim_crm_user_id', 'sfdc_opportunity.crm_business_dev_rep_id', 'sfdc_opportunity.crm_sales_dev_rep_id', 'sfdc_opportunity.opportunity_owner_role']) }} AS dim_crm_opportunity_owner_sk, -- TBD if other columns required for unique values

      -- Descriptive columns
      sfdc_opportunity.invoice_number AS invoice_number,
      sfdc_opportunity.next_steps AS next_steps,

      -- Dates

      -- only including date id columns rather than the natural dates themselves
      {# sfdc_opportunity.created_date, #}
      sfdc_opportunity.created_date_id,
      {# sfdc_opportunity.sales_accepted_date, #}
      sfdc_opportunity.sales_accepted_date_id,
      {# sfdc_opportunity.close_date, #}
      sfdc_opportunity.close_date_id,
      sfdc_opportunity.arr_created_date_id,
      {# sfdc_opportunity.arr_created_date, #}


      -- considering having opportunity stages as separate model
      {# sfdc_opportunity.stage_0_pending_acceptance_date, #}
      sfdc_opportunity.stage_0_pending_acceptance_date_id,
      {# sfdc_opportunity.stage_1_discovery_date, #}
      sfdc_opportunity.stage_1_discovery_date_id,
      {# sfdc_opportunity.stage_2_scoping_date, #}
      sfdc_opportunity.stage_2_scoping_date_id,
      {# sfdc_opportunity.stage_3_technical_evaluation_date, #}
      sfdc_opportunity.stage_3_technical_evaluation_date_id,
      {# sfdc_opportunity.stage_4_proposal_date, #}
      sfdc_opportunity.stage_4_proposal_date_id,
      {# sfdc_opportunity.stage_5_negotiating_date, #}
      sfdc_opportunity.stage_5_negotiating_date_id,
      {# sfdc_opportunity.stage_6_awaiting_signature_date, #}
      sfdc_opportunity.stage_6_awaiting_signature_date_id,
      {# sfdc_opportunity.stage_6_closed_won_date, #}
      sfdc_opportunity.stage_6_closed_won_date_id,
      {# sfdc_opportunity.stage_6_closed_lost_date, #}
      sfdc_opportunity.stage_6_closed_lost_date_id,
      sfdc_opportunity.days_in_0_pending_acceptance, -- do these get updated each day for the latest stage?
      sfdc_opportunity.days_in_1_discovery,
      sfdc_opportunity.days_in_2_scoping,
      sfdc_opportunity.days_in_3_technical_evaluation,
      sfdc_opportunity.days_in_4_proposal,
      sfdc_opportunity.days_in_5_negotiating,

      -- dates continued 
      sfdc_opportunity.subscription_start_date_id,
      sfdc_opportunity.subscription_end_date_id,
      sfdc_opportunity.sales_qualified_date_id,
      {# sfdc_opportunity.last_activity_date, #}
      sfdc_opportunity.last_activity_date_id,
      {# sfdc_opportunity.sales_last_activity_date, #}
      sfdc_opportunity.sales_last_activity_date_id,
      {# sfdc_opportunity.technical_evaluation_date, #}
      sfdc_opportunity.technical_evaluation_date_id,


      -- Additive fields
      sfdc_opportunity.arr_basis,
      sfdc_opportunity.incremental_acv                            AS iacv,
      sfdc_opportunity.net_incremental_acv                        AS net_iacv,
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