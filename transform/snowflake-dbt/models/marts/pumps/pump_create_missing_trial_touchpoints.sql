{{
  config(
    materialized='table',
    tags=["mnpi_exception"]
  )
}}

{{ simple_cte([
    ('mart_crm_person','mart_crm_person'),
    ('mart_marketo_activity','mart_marketo_activity')
]) }}

, find_trials_without_touchpoints_in_marketo AS (
  SELECT
    mart_crm_person.sfdc_record_id,
    mart_crm_person.marketo_lead_id,
    mart_marketo_activity.dim_marketo_activity_id,
    mart_marketo_activity.activity_date,
    'gitlab.com/-/trial_registrations/new' AS landing_page,
    'gitlab.com/-/trial_registrations/new' AS form_page,
    'hightouch' AS utm_source,
    'leadscoring' AS utm_medium
  FROM mart_crm_person
    LEFT JOIN mart_marketo_activity
        ON mart_crm_person.marketo_lead_id=mart_marketo_activity.dim_marketo_person_id
WHERE 
    mart_crm_person.bizible_mql_touchpoint_id IS NULL
    AND mart_crm_person.mql_date_latest_pt >= '2025-02-01'
    AND mart_marketo_activity.activity_date < mart_crm_person.mql_date_latest_pt
    AND mart_marketo_activity.in_current_scoring_model = TRUE
    AND mart_marketo_activity.scored_action in ('Trial - Personal', 'Trial - Business')
)
SELECT
*
FROM
find_trials_without_touchpoints_in_marketo
