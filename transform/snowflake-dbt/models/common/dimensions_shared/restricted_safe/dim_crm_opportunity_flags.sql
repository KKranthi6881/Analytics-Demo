{{ config(
    tags=["six_hourly"],
    cluster_by=["is_closed_won", "is_sao"]
) }}

{{ config({
    "post-hook": "{{ missing_member_column(primary_key = 'dim_crm_opportunity_id') }}"
    })
}}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 1

), final_opportunities AS (

    SELECT DISTINCT -- note that we get the distinct combinations of flags. This remains performant even at large row numbers owing to the flags beeing boolean

      -- Surrogate Key 
      {{ dbt_utils.generate_surrogate_key(['is_won', 'valid_deal_count', 'is_closed', 'is_edu_oss', 'is_ps_opp', 'is_sao', 'is_win_rate_calc', 'is_net_arr_pipeline_created', 'is_net_arr_closed_deal', 'is_new_logo_first_order', 'is_closed_won', 'is_web_portal_purchase', 'is_stage_1_plus', 'is_stage_3_plus', 'is_stage_4_plus', 'is_lost', 'is_open', 'is_active', 'is_risky', 'is_credit', 'is_renewal', 'is_refund', 'is_deleted', 'is_duplicate', 'is_excluded_from_pipeline_created', 'is_contract_reset', 'is_comp_new_logo_override', 'is_eligible_open_pipeline', 'is_eligible_asp_analysis', 'is_eligible_age_analysis', 'is_eligible_churn_contraction', 'is_booked_net_arr', 'is_downgrade', 'critical_deal_flag', 'is_abm_tier_sao', 'is_abm_tier_closed_won']) }} AS dim_crm_opportunity_flags_sk,

      -- Opportunity Status/Stage
      is_won,
      is_closed,
      is_lost,
      is_open,
      is_active,
      is_stage_1_plus,
      is_stage_3_plus,
      is_stage_4_plus,
      is_closed_won,

      -- Deal Type Classification
      is_edu_oss,
      is_ps_opp, 
      is_sao,
      is_new_logo_first_order,
      is_renewal,
      is_refund,
      is_web_portal_purchase,
      is_credit,
      is_downgrade,
      is_contract_reset,

      -- Pipeline and Revenue Tracking
      is_net_arr_pipeline_created,
      is_net_arr_closed_deal,
      is_booked_net_arr,
      is_win_rate_calc,

      -- Deal Quality/Risk Indicators
      is_risky,
      critical_deal_flag,
      valid_deal_count,

      -- Account Based Marketing (ABM)
      is_abm_tier_sao,
      is_abm_tier_closed_won,

      -- Data Quality/Exclusions
      is_deleted,
      is_duplicate,
      is_excluded_from_pipeline_created,
      is_comp_new_logo_override,

      -- Analysis Eligibility
      is_eligible_open_pipeline,
      is_eligible_asp_analysis,
      is_eligible_age_analysis,
      is_eligible_churn_contraction

    FROM prep_crm_opportunity

)
SELECT *
FROM final_opportunities