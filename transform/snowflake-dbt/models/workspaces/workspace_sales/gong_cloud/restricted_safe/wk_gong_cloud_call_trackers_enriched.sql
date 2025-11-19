WITH conversation_trackers AS (
  SELECT *
  FROM {{ ref('gong_cloud_conversation_trackers_source') }}
  WHERE NOT is_deleted
),

trackers AS (
  SELECT *
  FROM {{ ref('gong_cloud_trackers_source') }}
  WHERE NOT is_deleted
),

calls AS (
  SELECT 
    conversation_id,
    conversation_key,
    call_url
  FROM {{ ref('gong_cloud_calls_source') }}
  WHERE NOT is_deleted
),

-- Get transcript data to extract tracker phrases and timing
transcripts AS (
  SELECT *
  FROM {{ ref('gong_cloud_call_transcripts_source') }}
  WHERE NOT is_deleted
),

-- Get conversation participants for speaker mapping
participants AS (
  SELECT 
    conversation_key,
    speaker_id,
    user_id,
    participant_name,
    participant_email_address,
    participant_affiliation
  FROM {{ ref('gong_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted
),

enriched_call_trackers AS (
  SELECT
    -- Core identifiers (mapping to original gong_call_tracker_source structure)
    conversation_trackers.tracker_id,
    calls.conversation_id::NUMBER AS call_id,
    
    -- Tracker details from trackers table
    trackers.tracker_name,
    trackers.tracker_type AS type,
    
    -- Extract phrase from tracker keywords (simplified - would need more complex logic for actual phrases)
    trackers.tracker_keywords AS phrase,
    
    -- Timing information (placeholder - would need transcript parsing for actual timing)
    0 AS start_time,  -- Would need to parse transcript JSON to get actual timing
    
    -- Speaker information (placeholder - would need transcript analysis)
    COALESCE(
      participants.speaker_id::VARCHAR,
      'unknown'
    ) AS speaker_id,
    
    -- Count as value (from conversation_trackers)
    conversation_trackers.tracker_count AS value,
    
    -- Additional enriched fields from Gong Cloud
    trackers.workspace_id,
    trackers.tracker_keywords,
    conversation_trackers.conversation_key,
    
    -- Participant context
    participants.user_id AS speaker_user_id,
    participants.participant_name AS speaker_name,
    participants.participant_email_address AS speaker_email,
    participants.participant_affiliation AS speaker_affiliation,
    
    -- Metadata
    conversation_trackers.etl_modified_at AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM conversation_trackers
  INNER JOIN trackers 
    ON conversation_trackers.tracker_id = trackers.tracker_id
  INNER JOIN calls 
    ON conversation_trackers.conversation_key = calls.conversation_key
  LEFT JOIN participants 
    ON conversation_trackers.conversation_key = participants.conversation_key
    -- Note: This join might create multiple rows per tracker if multiple participants
    -- In production, you'd want to handle this based on business requirements
)

SELECT * FROM enriched_call_trackers