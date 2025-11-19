WITH calls AS (
  SELECT 
    conversation_id,
    conversation_key,
    call_title,
    effective_start_at
  FROM {{ ref('gong_cloud_calls_source') }}
  WHERE NOT is_deleted
),

-- Get interaction statistics
interaction_stats AS (
  SELECT *
  FROM {{ ref('gong_cloud_interaction_stats_source') }}
  WHERE NOT is_deleted
),

-- Get conversation participants for speaker context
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

-- Get comments as a form of interaction
comments AS (
  SELECT 
    conversation_key,
    user_id,
    time_in_call_seconds,
    comment_text,
    created_at,
    comment_id,
    etl_modified_at
  FROM {{ ref('gong_cloud_comments_source') }}
  WHERE NOT is_deleted
),

-- Create interaction records from various sources
call_interactions AS (
  -- Interactions from interaction stats (talk ratio, questions, etc.)
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'talk_ratio' AS name,
    interaction_stats.interaction_talk_ratio AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    interaction_stats.user_id AS speaker_id,
    'Talk ratio during the call' AS snippet,
    calls.conversation_key,
    interaction_stats.etl_modified_at
  FROM calls
  INNER JOIN interaction_stats 
    ON calls.conversation_key = interaction_stats.conversation_key
  WHERE interaction_stats.interaction_talk_ratio IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'longest_monologue' AS name,
    interaction_stats.interaction_longest_monologue AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    interaction_stats.user_id AS speaker_id,
    'Longest monologue duration' AS snippet,
    calls.conversation_key,
    interaction_stats.etl_modified_at
  FROM calls
  INNER JOIN interaction_stats 
    ON calls.conversation_key = interaction_stats.conversation_key
  WHERE interaction_stats.interaction_longest_monologue IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'interactivity' AS name,
    interaction_stats.interaction_interactivity AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    interaction_stats.user_id AS speaker_id,
    'Interactivity score' AS snippet,
    calls.conversation_key,
    interaction_stats.etl_modified_at
  FROM calls
  INNER JOIN interaction_stats 
    ON calls.conversation_key = interaction_stats.conversation_key
  WHERE interaction_stats.interaction_interactivity IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'patience' AS name,
    interaction_stats.interaction_patience AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    interaction_stats.user_id AS speaker_id,
    'Patience score' AS snippet,
    calls.conversation_key,
    interaction_stats.etl_modified_at
  FROM calls
  INNER JOIN interaction_stats 
    ON calls.conversation_key = interaction_stats.conversation_key
  WHERE interaction_stats.interaction_patience IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'question_rate' AS name,
    interaction_stats.interaction_question_rate AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    interaction_stats.user_id AS speaker_id,
    'Question rate during call' AS snippet,
    calls.conversation_key,
    interaction_stats.etl_modified_at
  FROM calls
  INNER JOIN interaction_stats 
    ON calls.conversation_key = interaction_stats.conversation_key
  WHERE interaction_stats.interaction_question_rate IS NOT NULL
  
  UNION ALL
  
  -- Interactions from comments
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'comment' AS name,
    1 AS value,  -- Comment count
    comments.time_in_call_seconds AS snippet_start_time,
    NULL AS value_end_time,
    comments.user_id AS speaker_id,
    comments.comment_text AS snippet,
    calls.conversation_key,
    comments.etl_modified_at
  FROM calls
  INNER JOIN comments 
    ON calls.conversation_key = comments.conversation_key
),

enriched_interactions AS (
  SELECT
    -- Core identifiers (mapping to original gong_call_interaction_source structure)
    call_interactions.call_id,
    call_interactions.name,
    call_interactions.value,
    call_interactions.snippet_start_time,
    call_interactions.value_end_time,
    call_interactions.speaker_id,
    call_interactions.snippet,
    
    -- Additional context from participants
    participants.participant_name AS speaker_name,
    participants.participant_email_address AS speaker_email,
    participants.participant_affiliation AS speaker_affiliation,
    
    -- Additional enriched fields
    call_interactions.conversation_key,
    
    -- Metadata
    call_interactions.etl_modified_at AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM call_interactions
  LEFT JOIN participants 
    ON call_interactions.conversation_key = participants.conversation_key 
    AND call_interactions.speaker_id = participants.user_id
)

SELECT * FROM enriched_interactions