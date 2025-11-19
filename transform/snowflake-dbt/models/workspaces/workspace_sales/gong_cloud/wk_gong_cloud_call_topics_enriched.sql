WITH calls AS (
  SELECT 
    conversation_id,
    conversation_key,
    call_spotlight,
    call_spotlight_key_points
  FROM {{ ref('gong_cloud_calls_source') }}
  WHERE NOT is_deleted
),

-- Extract topics from call spotlight and key points
call_topics AS (
  -- Topics from call spotlight key points
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    key_point.value::VARCHAR AS name,
    NULL AS duration,  -- Duration not available in gong_data_cloud
    calls.conversation_key,
    'key_point' AS topic_source,
    calls.call_spotlight
  FROM calls
  LEFT JOIN LATERAL FLATTEN(input => calls.call_spotlight_key_points) AS key_point
  WHERE key_point.value IS NOT NULL
  
  UNION ALL
  
  -- Topics from call spotlight JSON (if it contains topic information)
  -- This would need to be adjusted based on actual call_spotlight JSON structure
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    spotlight_topic.value:name::VARCHAR AS name,
    spotlight_topic.value:duration::NUMBER AS duration,
    calls.conversation_key,
    'spotlight' AS topic_source,
    calls.call_spotlight
  FROM calls
  LEFT JOIN LATERAL FLATTEN(input => calls.call_spotlight:topics) AS spotlight_topic
  WHERE spotlight_topic.value:name IS NOT NULL
),

-- Get conversation context for additional topic information
conversation_contexts AS (
  SELECT 
    conversation_key,
    fields_snapshot,
    mapped_fields_snapshot,
    object_type
  FROM {{ ref('gong_cloud_conversation_contexts_source') }}
  WHERE NOT is_deleted
),

enriched_topics AS (
  SELECT
    -- Core identifiers (mapping to original gong_call_topic_source structure)
    call_topics.call_id,
    call_topics.name,
    call_topics.duration,
    
    -- Additional enriched fields from Gong Data Cloud
    call_topics.conversation_key,
    call_topics.topic_source,
    
    -- Context information
    conversation_contexts.object_type AS context_object_type,
    conversation_contexts.fields_snapshot AS context_fields,
    conversation_contexts.mapped_fields_snapshot AS context_mapped_fields,
    
    -- Metadata
    CURRENT_TIMESTAMP AS _fivetran_synced,  -- Using current timestamp as placeholder
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM call_topics
  LEFT JOIN conversation_contexts 
    ON call_topics.conversation_key = conversation_contexts.conversation_key
  WHERE call_topics.name IS NOT NULL
)

SELECT * FROM enriched_topics

-- Note: This model makes assumptions about the call_spotlight JSON structure
-- The actual implementation would need to be adjusted based on the specific format
-- of the call_spotlight data in the gong_cloud_calls_source table