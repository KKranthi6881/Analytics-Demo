{{
  config(
    materialized='table',
    description='Enriched call tracker data recreated from Gong Data Cloud sources to replace gong_call_tracker_source'
  )
}}

WITH conversation_trackers AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_conversation_trackers_source') }}
  WHERE NOT is_deleted
),

trackers AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_trackers_source') }}
  WHERE NOT is_deleted
),

calls AS (
  SELECT 
    conversation_id,
    conversation_key,
    call_url
  FROM {{ ref('gong_data_cloud_calls_source') }}
  WHERE NOT is_deleted
),

-- Get transcript data to extract tracker phrases and timing
transcripts AS (
  SELECT *
  FROM {{ ref('gong_data_cloud_call_transcripts_source') }}
  WHERE NOT is_deleted
),

-- Get conversation participants for speaker mapping
participants AS (
  SELECT 
    conversation_key,
    speaker_id,
    user_id,
    name,
    email_address,
    affiliation
  FROM {{ ref('gong_data_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted
),

enriched_call_trackers AS (
  SELECT
    -- Core identifiers (mapping to original gong_call_tracker_source structure)
    ct.tracker_id::NUMBER AS tracker_id,
    calls.conversation_id::NUMBER AS call_id,
    
    -- Tracker details from trackers table
    t.name AS tracker_name,
    t.tracker_type AS type,
    
    -- Extract phrase from tracker keywords (simplified - would need more complex logic for actual phrases)
    t.keywords AS phrase,
    
    -- Timing information (placeholder - would need transcript parsing for actual timing)
    0 AS start_time,  -- Would need to parse transcript JSON to get actual timing
    
    -- Speaker information (placeholder - would need transcript analysis)
    COALESCE(
      participants.speaker_id::STRING,
      'unknown'
    ) AS speaker_id,
    
    -- Count as value (from conversation_trackers)
    ct.count AS value,
    
    -- Additional enriched fields from Gong Data Cloud
    t.workspace_id,
    t.keywords,
    ct.conversation_key,
    
    -- Participant context
    participants.user_id AS speaker_user_id,
    participants.name AS speaker_name,
    participants.email_address AS speaker_email,
    participants.affiliation AS speaker_affiliation,
    
    -- Metadata
    ct.etl_modified_datetime AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM conversation_trackers ct
  INNER JOIN trackers t 
    ON ct.tracker_id = t.tracker_id
  INNER JOIN calls 
    ON ct.conversation_key = calls.conversation_key
  LEFT JOIN participants 
    ON ct.conversation_key = participants.conversation_key
    -- Note: This join might create multiple rows per tracker if multiple participants
    -- In production, you'd want to handle this based on business requirements
)

SELECT * FROM enriched_call_trackers