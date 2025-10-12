{{
  config(
    materialized='table',
    description='Enriched call interaction data recreated from Gong Cloud sources to replace gong_call_interaction_source'
  )
}}

WITH calls AS (
  SELECT 
    conversation_id,
    conversation_key,
    title,
    effective_start_datetime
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
    name,
    email_address,
    affiliation
  FROM {{ ref('gong_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted
),

-- Get comments as a form of interaction
comments AS (
  SELECT 
    conversation_key,
    user_id,
    time_in_call_sec,
    comment,
    created_datetime,
    comment_id
  FROM {{ ref('gong_cloud_comments_source') }}
  WHERE NOT is_deleted
),

-- Create interaction records from various sources
call_interactions AS (
  -- Interactions from interaction stats (talk ratio, questions, etc.)
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'talk_ratio' AS name,
    stats.talk_ratio AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    stats.user_id AS speaker_id,
    'Talk ratio during the call' AS snippet,
    calls.conversation_key,
    stats.etl_modified_datetime
  FROM calls
  INNER JOIN interaction_stats stats 
    ON calls.conversation_key = stats.conversation_key
  WHERE stats.talk_ratio IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'longest_monologue' AS name,
    stats.longest_monologue AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    stats.user_id AS speaker_id,
    'Longest monologue duration' AS snippet,
    calls.conversation_key,
    stats.etl_modified_datetime
  FROM calls
  INNER JOIN interaction_stats stats 
    ON calls.conversation_key = stats.conversation_key
  WHERE stats.longest_monologue IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'interactivity' AS name,
    stats.interactivity AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    stats.user_id AS speaker_id,
    'Interactivity score' AS snippet,
    calls.conversation_key,
    stats.etl_modified_datetime
  FROM calls
  INNER JOIN interaction_stats stats 
    ON calls.conversation_key = stats.conversation_key
  WHERE stats.interactivity IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'patience' AS name,
    stats.patience AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    stats.user_id AS speaker_id,
    'Patience score' AS snippet,
    calls.conversation_key,
    stats.etl_modified_datetime
  FROM calls
  INNER JOIN interaction_stats stats 
    ON calls.conversation_key = stats.conversation_key
  WHERE stats.patience IS NOT NULL
  
  UNION ALL
  
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'question_rate' AS name,
    stats.question_rate AS value,
    NULL AS snippet_start_time,
    NULL AS value_end_time,
    stats.user_id AS speaker_id,
    'Question rate during call' AS snippet,
    calls.conversation_key,
    stats.etl_modified_datetime
  FROM calls
  INNER JOIN interaction_stats stats 
    ON calls.conversation_key = stats.conversation_key
  WHERE stats.question_rate IS NOT NULL
  
  UNION ALL
  
  -- Interactions from comments
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    'comment' AS name,
    1 AS value,  -- Comment count
    comments.time_in_call_sec AS snippet_start_time,
    NULL AS value_end_time,
    comments.user_id AS speaker_id,
    comments.comment AS snippet,
    calls.conversation_key,
    comments.created_datetime AS etl_modified_datetime
  FROM calls
  INNER JOIN comments 
    ON calls.conversation_key = comments.conversation_key
),

enriched_interactions AS (
  SELECT
    -- Core identifiers (mapping to original gong_call_interaction_source structure)
    ci.call_id,
    ci.name,
    ci.value,
    ci.snippet_start_time,
    ci.value_end_time,
    ci.speaker_id,
    ci.snippet,
    
    -- Additional context from participants
    p.name AS speaker_name,
    p.email_address AS speaker_email,
    p.affiliation AS speaker_affiliation,
    
    -- Additional enriched fields
    ci.conversation_key,
    
    -- Metadata
    ci.etl_modified_datetime AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM call_interactions ci
  LEFT JOIN participants p 
    ON ci.conversation_key = p.conversation_key 
    AND ci.speaker_id = p.user_id
)

SELECT * FROM enriched_interactions