{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('dim_crm_command_plan', 'dim_crm_command_plan'),
    ('prep_crm_opportunity', 'prep_crm_opportunity')


]) }}

, opportunities_live AS (

    SELECT *
    FROM prep_crm_opportunity
    WHERE is_live = 1
    LIMIT 100

), key_creation AS (

    SELECT 

      -- Keys
      opportunities_live.dim_crm_opportunity_id        AS opportunity_id,
      {{ dbt_utils.generate_surrogate_key(['opportunities_live.cp_why_now', 'opportunities_live.cp_why_do_anything_at_all', 'opportunities_live.cp_close_plan', 'opportunities_live.cp_identify_pain', 'opportunities_live.cp_decision_criteria', 'opportunities_live.cp_metrics', 'opportunities_live.cp_help', 'opportunities_live.cp_score']) }} AS dim_crm_command_plan_sk,

      -- Descriptive columns
      opportunities_live.invoice_number AS invoice_number,
      opportunities_live.next_steps AS next_steps,

      -- Dates
      {# opportunities_live.created_date, #}
      opportunities_live.created_date_id,
      {# opportunities_live.sales_accepted_date, #}
      opportunities_live.sales_accepted_date_id,
      {# opportunities_live.close_date, #}
      opportunities_live.close_date_id,
      opportunities_live.arr_created_date_id,
      {# opportunities_live.arr_created_date, #}


      -- considering having opportunity stages as separate model
      {# opportunities_live.stage_0_pending_acceptance_date, #}
      opportunities_live.stage_0_pending_acceptance_date_id,
      {# opportunities_live.stage_1_discovery_date, #}
      opportunities_live.stage_1_discovery_date_id,
      {# opportunities_live.stage_2_scoping_date, #}
      opportunities_live.stage_2_scoping_date_id,
      {# opportunities_live.stage_3_technical_evaluation_date, #}
      opportunities_live.stage_3_technical_evaluation_date_id,
      {# opportunities_live.stage_4_proposal_date, #}
      opportunities_live.stage_4_proposal_date_id,
      {# opportunities_live.stage_5_negotiating_date, #}
      opportunities_live.stage_5_negotiating_date_id,
      {# opportunities_live.stage_6_awaiting_signature_date, #}
      opportunities_live.stage_6_awaiting_signature_date_id,
      {# opportunities_live.stage_6_closed_won_date, #}
      opportunities_live.stage_6_closed_won_date_id,
      {# opportunities_live.stage_6_closed_lost_date, #}
      opportunities_live.stage_6_closed_lost_date_id,
      opportunities_live.days_in_0_pending_acceptance,
      opportunities_live.days_in_1_discovery,
      opportunities_live.days_in_2_scoping,
      opportunities_live.days_in_3_technical_evaluation,
      opportunities_live.days_in_4_proposal,
      opportunities_live.days_in_5_negotiating,

      -- dates continued 
      opportunities_live.subscription_start_date_id,
      opportunities_live.subscription_end_date_id,
      opportunities_live.sales_qualified_date_id,
      {# opportunities_live.last_activity_date, #}
      opportunities_live.last_activity_date_id,
      {# opportunities_live.sales_last_activity_date, #}
      opportunities_live.sales_last_activity_date_id,
      {# opportunities_live.technical_evaluation_date, #}
      opportunities_live.technical_evaluation_date_id,


      -- Measures
      opportunities_live.arr_basis,
      opportunities_live.incremental_acv                            AS iacv,
      opportunities_live.net_incremental_acv                        AS net_iacv,
      opportunities_live.opportunity_based_iacv_to_net_arr_ratio,
      opportunities_live.segment_order_type_iacv_to_net_arr_ratio,
      opportunities_live.calculated_from_ratio_net_arr,
      opportunities_live.net_arr,
      opportunities_live.net_arr_stage_1,
      opportunities_live.xdr_net_arr_stage_1,
      opportunities_live.xdr_net_arr_stage_3,
      opportunities_live.enterprise_agile_planning_net_arr,
      opportunities_live.duo_net_arr,
      opportunities_live.raw_net_arr,
      opportunities_live.created_and_won_same_quarter_net_arr,
      opportunities_live.new_logo_count,
      opportunities_live.amount,
      opportunities_live.open_1plus_deal_count,
      opportunities_live.open_3plus_deal_count,
      opportunities_live.open_4plus_deal_count,
      opportunities_live.booked_deal_count,
      opportunities_live.churned_contraction_deal_count,
      opportunities_live.open_1plus_net_arr,
      opportunities_live.open_3plus_net_arr,
      opportunities_live.open_4plus_net_arr,
      opportunities_live.booked_net_arr,
      opportunities_live.churned_contraction_net_arr,
      opportunities_live.calculated_deal_count,
      opportunities_live.booked_churned_contraction_deal_count,
      opportunities_live.booked_churned_contraction_net_arr,
      opportunities_live.arr,
      opportunities_live.recurring_amount,
      opportunities_live.true_up_amount,
      opportunities_live.proserv_amount,
      opportunities_live.other_non_recurring_amount,
      opportunities_live.renewal_amount,
      opportunities_live.total_contract_value,
      opportunities_live.days_in_stage,
      opportunities_live.vsa_start_date_net_arr,
      opportunities_live.won_arr_basis_for_clari,
      opportunities_live.arr_basis_for_clari,
      opportunities_live.forecasted_churn_for_clari,
      opportunities_live.override_arr_basis_clari,
      opportunities_live.cycle_time_in_days,
      opportunities_live.created_arr,
      opportunities_live.closed_won_opps,
      opportunities_live.closed_opps,
      opportunities_live.created_deals,
      opportunities_live.positive_booked_deal_count,
      opportunities_live.positive_booked_net_arr,
      opportunities_live.positive_open_deal_count,
      opportunities_live.positive_open_net_arr,
      opportunities_live.closed_deals,
      opportunities_live.closed_net_arr


    FROM opportunities_live

)
SELECT *
FROM key_creation