{{
  config(
    materialized='table',
    description='Enriched transcript data recreated from Gong Cloud sources to replace gong_transcript_source'
  )
}}

WITH transcripts AS (
  SELECT *
  FROM {{ ref('gong_cloud_call_transcripts_source') }}
  WHERE NOT is_deleted
),

calls AS (
  SELECT 
    conversation_id,
    conversation_key
  FROM {{ ref('gong_cloud_calls_source') }}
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
  FROM {{ ref('gong_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted
),

-- Parse transcript JSON to extract individual sentences
-- Note: This is a simplified version - actual implementation would depend on transcript JSON structure
transcript_sentences AS (
  SELECT 
    t.conversation_key,
    calls.conversation_id AS call_id,
    t.workspace_id,
    
    -- Extract sentences from transcript JSON
    -- This is a placeholder - actual implementation would need to parse the specific JSON structure
    sentence_value.value:text::STRING AS sentence,
    sentence_value.value:speaker_id::STRING AS speaker_id,
    sentence_value.value:start_time::NUMBER AS start_time,
    sentence_value.value:end_time::NUMBER AS end_time,
    sentence_value.value:topic::STRING AS topic,
    ROW_NUMBER() OVER (PARTITION BY t.conversation_key ORDER BY sentence_value.value:start_time) AS sentence_index,
    
    t.etl_modified_datetime
    
  FROM transcripts t
  INNER JOIN calls 
    ON t.conversation_key = calls.conversation_key
  LEFT JOIN LATERAL FLATTEN(input => t.transcript:sentences) AS sentence_value
  -- Note: The above FLATTEN assumes transcript JSON has a 'sentences' array
  -- Actual structure may vary and would need to be adjusted
),

enriched_transcripts AS (
  SELECT
    -- Core identifiers (mapping to original gong_transcript_source structure)
    ts.call_id::NUMBER AS call_id,
    ts.sentence_index AS index,
    ts.workspace_id,
    
    -- Transcript content
    ts.sentence,
    ts.speaker_id,
    ts.topic,
    
    -- Timing information
    ts.start_time,
    ts.end_time,
    
    -- Speaker details from participants
    p.user_id AS speaker_user_id,
    p.name AS speaker_name,
    p.email_address AS speaker_email,
    p.affiliation AS speaker_affiliation,
    
    -- Additional context
    ts.conversation_key,
    
    -- Metadata
    ts.etl_modified_datetime AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM transcript_sentences ts
  LEFT JOIN participants p 
    ON ts.conversation_key = p.conversation_key 
    AND ts.speaker_id = p.speaker_id::STRING
)

SELECT * FROM enriched_transcripts

-- Note: This model makes assumptions about the transcript JSON structure
-- The actual implementation would need to be adjusted based on the specific format
-- of the transcript data in the gong_cloud_call_transcripts_source table