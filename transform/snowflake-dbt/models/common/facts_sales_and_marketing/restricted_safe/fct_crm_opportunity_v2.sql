{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('dim_crm_command_plan', 'dim_crm_command_plan'),

    ('prep_crm_opportunity', 'prep_crm_opportunity')


]) }}

, sfdc_opportunity AS (

    SELECT *
    FROM prep_crm_opportunity
    WHERE is_live = 1
    limit 1000

), key_creation AS (

    SELECT 
      sfdc_opportunity.dim_crm_opportunity_id        AS opportunity_id,
      {{ dbt_utils.generate_surrogate_key(['sfdc_opportunity.cp_why_now', 'sfdc_opportunity.cp_why_do_anything_at_all', 'sfdc_opportunity.cp_close_plan', 'sfdc_opportunity.cp_identify_pain', 'sfdc_opportunity.cp_decision_criteria', 'sfdc_opportunity.cp_metrics', 'sfdc_opportunity.cp_help', 'sfdc_opportunity.cp_score']) }} AS dim_crm_command_plan_sk
    FROM sfdc_opportunity

)
SELECT *
FROM key_creation