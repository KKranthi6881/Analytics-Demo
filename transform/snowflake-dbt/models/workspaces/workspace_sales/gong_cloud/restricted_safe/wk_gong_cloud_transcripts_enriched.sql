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

transcript_sentences AS (
  SELECT 
    t.conversation_key,
    calls.conversation_id AS call_id,
    t.workspace_id,
    
     sentence_value.value:text::VARCHAR AS sentence,
     sentence_value.value:start::NUMBER AS start_time,
     sentence_value.value:end::NUMBER AS end_time,
     speaker.value:speakerId::VARCHAR AS speaker_id,
     speaker.value:topic::VARCHAR AS topic,
    t.etl_modified_at
    
  FROM transcripts t
  INNER JOIN calls 
    ON t.conversation_key = calls.conversation_key,
  LATERAL FLATTEN(input => PARSE_JSON(t.transcript)) speaker,
  LATERAL FLATTEN(input => speaker.value:sentences) AS sentence_value
  

), enriched_transcripts AS (
  SELECT
    -- Core identifiers (mapping to original gong_transcript_source structure)
    ts.call_id::NUMBER AS call_id,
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
    ts.etl_modified_at AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM transcript_sentences ts
  LEFT JOIN participants p 
    ON ts.conversation_key = p.conversation_key 
    AND ts.speaker_id = p.speaker_id::VARCHAR
)

SELECT * FROM enriched_transcripts