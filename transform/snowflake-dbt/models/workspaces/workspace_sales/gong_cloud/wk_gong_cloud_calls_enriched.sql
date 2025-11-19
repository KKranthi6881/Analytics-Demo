
WITH calls AS (
  SELECT *
  FROM {{ ref('gong_cloud_calls_source') }}
  WHERE NOT is_deleted
),

conversations AS (
  SELECT *
  FROM {{ ref('gong_cloud_conversations_source') }}
  WHERE NOT is_deleted
),

call_recordings AS (
  SELECT *
  FROM {{ ref('gong_cloud_call_recordings_source') }}
  WHERE NOT is_deleted
),

interaction_stats AS (
  SELECT *
  FROM {{ ref('gong_cloud_interaction_stats_source') }}
  WHERE NOT is_deleted
),

-- Get call participants to enrich call data
call_participants AS (
  SELECT 
    conversation_key,
    COUNT(*) AS total_participants,
    COUNT(CASE WHEN participant_affiliation = 'Internal' THEN 1 END) AS internal_participants,
    COUNT(CASE WHEN participant_affiliation = 'External' THEN 1 END) AS external_participants,
    ARRAY_AGG(DISTINCT CASE WHEN user_id IS NOT NULL THEN user_id END) AS participant_user_ids,
    ARRAY_AGG(DISTINCT CASE WHEN participant_email_address IS NOT NULL THEN participant_email_address END) AS participant_emails
  FROM {{ ref('gong_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted
  GROUP BY conversation_key
),

-- Get meeting details
meetings AS (
  SELECT *
  FROM {{ ref('gong_cloud_meetings_source') }}
  WHERE NOT is_deleted
),

enriched_calls AS (
  SELECT
    -- Core call identifiers (mapping to original gong_call_source structure)
    calls.conversation_id AS call_id,
    calls.call_url AS url,
    
    -- Media information (reconstructed from recordings)
    OBJECT_CONSTRUCT(
      'audio_url', call_recordings.conversation_key,
      'video_url', call_recordings.conversation_key,
      'duration_seconds', call_recordings.duration_seconds,
      'media_type', call_recordings.recording_media_type,
      'language', call_recordings.recording_language
    ) AS media,
    
    -- Custom data placeholder (would need specific business logic)
    NULL AS custom_data,
    
    -- Call disposition and privacy
    calls.call_disposition AS sdr_disposition,
    calls.is_private,
    calls.provider_unique_id AS client_unique_id,
    calls.call_direction,
    
    -- Languages (from recordings)
    ARRAY_CONSTRUCT(call_recordings.recording_language) AS languages,
    calls.call_scope,
    
    -- Duration from recordings (convert to seconds if needed)
    COALESCE(call_recordings.duration_seconds, 0) AS duration_seconds,
    calls.call_title,
    
    -- Meeting URL from meetings table
    meetings.meeting_title AS meeting_url,
    
    -- Systems information (reconstructed)
    OBJECT_CONSTRUCT(
      'source_system', calls.source_system,
      'workspace_id', calls.workspace_id
    ) AS systems,
    
    -- Purpose (derived from meeting type or call spotlight)
    COALESCE(meetings.meeting_type, calls.call_spotlight_type) AS purpose,
    
    -- Timestamps
    calls.planned_start_at AS scheduled_at,
    calls.call_url AS media_video_url,  -- Placeholder
    calls.call_url AS media_audio_url,  -- Placeholder
    
    -- Question counts
    calls.question_company_count AS company_question_count,
    calls.question_non_company_count AS non_company_question_count,
    
    -- Effective start time
    COALESCE(calls.effective_start_at, call_recordings.started_at) AS started_at,
    
    -- Additional enriched fields from Gong Cloud
    calls.call_spotlight,
    calls.call_spotlight_key_points,
    calls.call_spotlight_brief,
    calls.call_spotlight_outcome,
    calls.call_spotlight_next_steps,
    calls.call_spotlight_automatic_disposition,
    
    -- Interaction statistics
    interaction_stats.interaction_talk_ratio,
    interaction_stats.interaction_longest_monologue,
    interaction_stats.interaction_longest_customer_story,
    interaction_stats.interaction_interactivity,
    interaction_stats.interaction_patience,
    interaction_stats.interaction_question_rate,
    
    -- Participant information
    call_participants.total_participants,
    call_participants.internal_participants,
    call_participants.external_participants,
    call_participants.participant_user_ids,
    call_participants.participant_emails,
    
    -- Meeting details
    meetings.is_internal AS is_internal_meeting,
    meetings.is_recurring AS is_recurring_meeting,
    meetings.organizer_user_id,
    
    -- Browser and presentation metrics
    calls.browser_duration_seconds,
    calls.presentation_duration_seconds,
    calls.webcam_owner_duration_seconds,
    calls.webcam_non_company_duration_seconds,
    
    -- Metadata
    calls.owner_id,
    calls.workspace_id,
    calls.conversation_key,
    calls.call_status,
    calls.etl_modified_at AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM calls
  LEFT JOIN conversations 
    ON calls.conversation_key = conversations.conversation_key
  LEFT JOIN call_recordings 
    ON calls.conversation_key = call_recordings.conversation_key
  LEFT JOIN interaction_stats 
    ON calls.conversation_key = interaction_stats.conversation_key
  LEFT JOIN call_participants 
    ON calls.conversation_key = call_participants.conversation_key
  LEFT JOIN meetings 
    ON calls.conversation_key = meetings.conversation_key
)

SELECT * FROM enriched_calls