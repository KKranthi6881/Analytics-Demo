{{ simple_cte([
    ('prep_marketo_activity','prep_marketo_activity')
]) }}

, final AS (

    SELECT
        marketo_activity_sk,
        dim_marketo_person_id,
        dim_marketo_activity_id,
        campaign_id,
        marketo_campaign_id,
        marketo_form_id,
        marketo_webpage_id,
        marketo_nurture_id,
        marketo_nurture_previous_track_id,
        marketo_nurture_new_track_id,
        activity_type_id,
        marketo_email_id,
        marketo_campaign_run_id,
        marketo_email_program_step_id,
        push_lead_to_marketo_source_id
    FROM prep_marketo_activity

)

SELECT *
FROM final