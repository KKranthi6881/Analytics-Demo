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
    participant_name,
    participant_email_address,
    participant_affiliation
  FROM {{ ref('gong_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted
),  

transcript_sentences AS (
  SELECT 
    transcripts.conversation_key,
    calls.conversation_id AS call_id,
    transcripts.workspace_id,
    
     sentence_value.value:text::VARCHAR AS sentence,
     sentence_value.value:start::NUMBER AS start_time,
     sentence_value.value:end::NUMBER AS end_time,
     speaker.value:speakerId::VARCHAR AS speaker_id,
     speaker.value:topic::VARCHAR AS topic,
    transcripts.etl_modified_at
    
  FROM transcripts
  INNER JOIN calls 
    ON transcripts.conversation_key = calls.conversation_key,
  LATERAL FLATTEN(input => PARSE_JSON(transcripts.call_transcript)) speaker,
  LATERAL FLATTEN(input => speaker.value:sentences) AS sentence_value
  

), enriched_transcripts AS (
  SELECT
    -- Core identifiers (mapping to original gong_transcript_source structure)
    transcript_sentences.call_id::NUMBER AS call_id,
    transcript_sentences.workspace_id,
    
    -- Transcript content
    transcript_sentences.sentence,
    transcript_sentences.speaker_id,
    transcript_sentences.topic,
    
    -- Timing information
    transcript_sentences.start_time,
    transcript_sentences.end_time,
    
    -- Speaker details from participants
    participants.user_id AS speaker_user_id,
    participants.participant_name AS speaker_name,
    participants.participant_email_address AS speaker_email,
    participants.participant_affiliation AS speaker_affiliation,
    
    -- Additional context
    transcript_sentences.conversation_key,
    
    -- Metadata
    transcript_sentences.etl_modified_at AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM transcript_sentences
  LEFT JOIN participants 
    ON transcript_sentences.conversation_key = participants.conversation_key 
    AND transcript_sentences.speaker_id = participants.speaker_id::VARCHAR
)

SELECT * FROM enriched_transcripts