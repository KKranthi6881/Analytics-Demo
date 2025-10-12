{{
  config(
    materialized='table',
    description='Enriched call data recreated from Gong Data Cloud sources to replace gong_call_source'
  )
}}

WITH calls AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_calls_source') }}
  WHERE NOT is_deleted
),

conversations AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_conversations_source') }}
  WHERE NOT is_deleted
),

call_recordings AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_call_recordings_source') }}
  WHERE NOT is_deleted
),

interaction_stats AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_interaction_stats_source') }}
  WHERE NOT is_deleted
),

-- Get call participants to enrich call data
call_participants AS (
  SELECT 
    conversation_key,
    COUNT(*) AS total_participants,
    COUNT(CASE WHEN affiliation = 'Internal' THEN 1 END) AS internal_participants,
    COUNT(CASE WHEN affiliation = 'External' THEN 1 END) AS external_participants,
    ARRAY_AGG(DISTINCT user_id) FILTER (WHERE user_id IS NOT NULL) AS participant_user_ids,
    ARRAY_AGG(DISTINCT email_address) FILTER (WHERE email_address IS NOT NULL) AS participant_emails
  FROM {{ ref('gong_data_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted
  GROUP BY conversation_key
),

-- Get meeting details
meetings AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_meetings_source') }}
  WHERE NOT is_deleted
),

enriched_calls AS (
  SELECT
    -- Core call identifiers (mapping to original gong_call_source structure)
    calls.conversation_id AS call_id,
    calls.call_url AS url,
    
    -- Media information (reconstructed from recordings)
    OBJECT_CONSTRUCT(
      'audio_url', recordings.conversation_key,
      'video_url', recordings.conversation_key,
      'duration', recordings.duration,
      'media_type', recordings.media_type,
      'language', recordings.language
    ) AS media,
    
    -- Custom data placeholder (would need specific business logic)
    NULL AS custom_data,
    
    -- Call disposition and privacy
    calls.disposition AS sdr_disposition,
    calls.is_private,
    calls.provider_unique_id AS client_unique_id,
    calls.direction,
    
    -- Languages (from recordings)
    ARRAY_CONSTRUCT(recordings.language) AS languages,
    calls.scope,
    
    -- Duration from recordings (convert to seconds if needed)
    COALESCE(recordings.duration, 0) AS duration_seconds,
    calls.title,
    
    -- Meeting URL from meetings table
    meetings.title AS meeting_url,
    
    -- Systems information (reconstructed)
    OBJECT_CONSTRUCT(
      'source_system', calls.source_system,
      'workspace_id', calls.workspace_id
    ) AS systems,
    
    -- Purpose (derived from meeting type or call spotlight)
    COALESCE(meetings.type, calls.call_spotlight_type) AS purpose,
    
    -- Timestamps
    calls.planned_start_datetime AS scheduled_at,
    calls.call_url AS media_video_url,  -- Placeholder
    calls.call_url AS media_audio_url,  -- Placeholder
    
    -- Question counts
    calls.question_company_count AS company_question_count,
    calls.question_non_company_count AS non_company_question_count,
    
    -- Effective start time
    COALESCE(calls.effective_start_datetime, recordings.start_datetime) AS started_at,
    
    -- Additional enriched fields from Gong Data Cloud
    calls.call_spotlight,
    calls.call_spotlight_key_points,
    calls.call_spotlight_brief,
    calls.call_spotlight_outcome,
    calls.call_spotlight_next_steps,
    calls.call_spotlight_automatic_disposition,
    
    -- Interaction statistics
    stats.talk_ratio,
    stats.longest_monologue,
    stats.longest_customer_story,
    stats.interactivity,
    stats.patience,
    stats.question_rate,
    
    -- Participant information
    participants.total_participants,
    participants.internal_participants,
    participants.external_participants,
    participants.participant_user_ids,
    participants.participant_emails,
    
    -- Meeting details
    meetings.is_internal AS is_internal_meeting,
    meetings.is_recurring AS is_recurring_meeting,
    meetings.organizer_user_id,
    
    -- Browser and presentation metrics
    calls.browser_duration_sec,
    calls.presentation_duration_sec,
    calls.webcam_owner_duration_sec,
    calls.webcam_non_company_duration_sec,
    
    -- Metadata
    calls.owner_id,
    calls.workspace_id,
    calls.conversation_key,
    calls.status,
    calls.etl_modified_datetime AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM calls
  LEFT JOIN conversations 
    ON calls.conversation_key = conversations.conversation_key
  LEFT JOIN call_recordings recordings 
    ON calls.conversation_key = recordings.conversation_key
  LEFT JOIN interaction_stats stats 
    ON calls.conversation_key = stats.conversation_key
  LEFT JOIN call_participants participants 
    ON calls.conversation_key = participants.conversation_key
  LEFT JOIN meetings 
    ON calls.conversation_key = meetings.conversation_key
)

SELECT * FROM enriched_calls