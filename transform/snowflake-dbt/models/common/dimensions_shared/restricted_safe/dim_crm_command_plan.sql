{{ config(
    tags=["six_hourly"]
) }}

{# {{ config({
    "post-hook": "{{ missing_member_column(primary_key = 'dim_crm_opportunity_id') }}"
    })
}} #}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 1
    limit 1000

), layered AS (

    SELECT
 
      -- Keys
      {{ dbt_utils.generate_surrogate_key(['cp_why_now', 'cp_why_do_anything_at_all', 'cp_close_plan', 'cp_identify_pain', 'cp_decision_criteria', 'cp_metrics', 'cp_help', 'cp_score']) }} AS dim_crm_command_plan_sk,

      -- Command Plan fields
      prep_crm_opportunity.cp_partner                AS cp_partner,
      prep_crm_opportunity.cp_paper_process          AS cp_paper_process,
      prep_crm_opportunity.cp_help                   AS cp_help,
      prep_crm_opportunity.cp_review_notes           AS cp_review_notes,
      prep_crm_opportunity.cp_use_cases              AS cp_use_cases,
      prep_crm_opportunity.cp_champion               AS cp_champion,
      prep_crm_opportunity.cp_close_plan             AS cp_close_plan,
      prep_crm_opportunity.cp_decision_criteria      AS cp_decision_criteria,
      prep_crm_opportunity.cp_decision_process       AS cp_decision_process,
      prep_crm_opportunity.cp_economic_buyer         AS cp_economic_buyer,
      prep_crm_opportunity.cp_identify_pain          AS cp_identify_pain,
      prep_crm_opportunity.cp_metrics                AS cp_metrics,
      prep_crm_opportunity.cp_risks                  AS cp_risks,
      prep_crm_opportunity.cp_value_driver           AS cp_value_driver,
      prep_crm_opportunity.cp_why_do_anything_at_all AS cp_why_do_anything_at_all,
      prep_crm_opportunity.cp_why_gitlab             AS cp_why_gitlab,
      prep_crm_opportunity.cp_why_now                AS cp_why_now,
      prep_crm_opportunity.cp_score                  AS cp_score
    
    FROM prep_crm_opportunity



)
select * from layered

