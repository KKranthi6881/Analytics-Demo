{{ config(
    tags=["six_hourly"]
) }}


WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 1
    limit 100

), layered AS (

    SELECT
 
      -- Keys

      -- potentially just pull in opportunity_id instead of generating the surrogate key, seeing that the command plan is based on the opportunity
      opportunity_id AS dim_crm_command_plan_sk -- renaming the surrogate key, as the command plan is unique for each opportunity
      
      {# {{ dbt_utils.generate_surrogate_key(['cp_why_now', 'cp_why_do_anything_at_all', 'cp_close_plan', 'cp_identify_pain', 'cp_decision_criteria', 'cp_metrics', 'cp_help', 'cp_score']) }} AS dim_crm_command_plan_sk, #}

      -- Command Plan fields
      cp_partner,
      cp_paper_process,
      cp_help,
      cp_review_notes,
      cp_use_cases,
      cp_champion,
      cp_close_plan,
      cp_decision_criteria,
      cp_decision_process,
      cp_economic_buyer,
      cp_identify_pain,
      cp_metrics,
      cp_risks,
      cp_value_driver,
      cp_why_do_anything_at_all,
      cp_why_gitlab,
      cp_why_now,
      cp_score
    
    FROM prep_crm_opportunity


)
select * from layered

