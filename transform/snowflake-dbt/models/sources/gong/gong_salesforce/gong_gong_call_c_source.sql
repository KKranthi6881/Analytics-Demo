WITH source AS (
  SELECT *
  FROM {{ source('gong_salesforce','gong_salesforce_call') }}
),

renamed AS (
  SELECT
    id::STRING AS gong_call_id,
    owner_id::STRING AS owner_id,
    is_deleted::BOOLEAN AS is_deleted,
    name::STRING AS gong_call_name,
    created_date::TIMESTAMP AS created_date,
    created_by_id::STRING AS created_by_id,
    last_modified_date::TIMESTAMP AS last_modified_date,
    last_modified_by_id::STRING AS last_modified_by_id,
    system_modstamp::TIMESTAMP AS system_modstamp,
    last_activity_date::DATE AS last_activity_date,
    last_viewed_date::TIMESTAMP AS last_viewed_date,
    last_referenced_date::TIMESTAMP AS last_referenced_date,
    
    -- Gong-specific fields
    gong_call_brief_c::STRING AS gong_call_brief,
    gong_call_duration_sec_c::FLOAT AS duration_seconds,
    gong_call_end_c::TIMESTAMP AS call_end_at,
    gong_call_highlights_next_steps_c::STRING AS call_highlights_next_steps,
    gong_call_id_c::STRING AS gong_call_external_id,
    gong_call_key_points_c::STRING AS call_key_points,
    gong_call_outcome_c::STRING AS call_outcome,
    gong_call_result_c::STRING AS call_result,
    gong_call_score_c::FLOAT AS call_score,
    gong_call_start_c::TIMESTAMP AS call_start_at,
    gong_direction_c::STRING AS direction,
    gong_is_private_c::BOOLEAN AS is_private,
    gong_language_c::STRING AS language,
    gong_media_c::STRING AS media,
    gong_opp_amount_time_of_call_c::FLOAT AS opp_amount_at_time_of_call,
    gong_opp_close_date_time_of_call_c::DATE AS opp_close_date_at_time_of_call,
    gong_opp_forecast_category_time_of_call_c::STRING AS opp_forecast_category_at_time_of_call,
    gong_opp_probability_time_of_call_c::FLOAT AS opp_probability_at_time_of_call,
    gong_opp_stage_time_of_call_c::STRING AS opp_stage_at_time_of_call,
    gong_participants_emails_c::STRING AS participants_emails,
    gong_primary_account_c::STRING AS primary_account_id,
    gong_primary_opportunity_c::STRING AS primary_opportunity_id,
    gong_primary_user_c::STRING AS primary_user_id,
    
    -- JSON fields
    gong_related_accounts_json_c::VARIANT AS related_accounts_json,
    gong_related_action_items_json_c::VARIANT AS related_action_items_json,
    gong_related_agenda_json_c::VARIANT AS related_agenda_json,
    gong_related_contacts_json_c::VARIANT AS related_contacts_json,
    gong_related_invitees_json_c::VARIANT AS related_invitees_json,
    gong_related_leads_json_c::VARIANT AS related_leads_json,
    gong_related_notes_json_c::VARIANT AS related_notes_json,
    gong_related_opportunities_json_c::VARIANT AS related_opportunities_json,
    gong_related_participants_json_c::VARIANT AS related_participants_json,
    gong_related_scorecards_json_c::VARIANT AS related_scorecards_json,
    gong_related_stats_json_c::VARIANT AS related_stats_json,
    gong_related_topics_json_c::VARIANT AS related_topics_json,
    gong_related_trackers_json_c::VARIANT AS related_trackers_json,
    
    gong_scope_c::STRING AS scope,
    gong_system_c::STRING AS system,
    gong_talk_time_them_c::FLOAT AS talk_time_them_seconds,
    gong_talk_time_us_c::FLOAT AS talk_time_us_seconds,
    gong_title_c::STRING AS title,
    gong_scheduled_c::TIMESTAMP AS scheduled_at,
    
    -- Fivetran fields
    _fivetran_deleted::BOOLEAN AS _fivetran_deleted,
    _fivetran_synced::TIMESTAMP AS _fivetran_synced
  FROM source
)

SELECT * FROM renamed
