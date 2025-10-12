{{
  config(
    materialized='table',
    description='Enriched call content action item data recreated from Gong Cloud sources to replace gong_call_content_action_item_source'
  )
}}

WITH calls AS (
  SELECT 
    conversation_id,
    conversation_key,
    call_spotlight,
    call_spotlight_next_steps
  FROM {{ ref('gong_cloud_calls_source') }}
  WHERE NOT is_deleted
),

-- Get comments which may contain action items
comments AS (
  SELECT 
    conversation_key,
    comment,
    user_id,
    created_datetime,
    comment_id,
    tags
  FROM {{ ref('gong_cloud_comments_source') }}
  WHERE NOT is_deleted
),

-- Extract action items from various sources
call_action_items AS (
  -- Action items from call spotlight next steps
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    calls.call_spotlight_next_steps AS snippet,
    'next_steps' AS action_item_source,
    calls.conversation_key,
    NULL AS user_id,
    NULL AS created_datetime,
    calls.call_spotlight
  FROM calls
  WHERE calls.call_spotlight_next_steps IS NOT NULL
  
  UNION ALL
  
  -- Action items from call spotlight JSON (if it contains action items)
  -- This would need to be adjusted based on actual call_spotlight JSON structure
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    spotlight_action.value:text::STRING AS snippet,
    'spotlight_action' AS action_item_source,
    calls.conversation_key,
    spotlight_action.value:assigned_to::STRING AS user_id,
    spotlight_action.value:created_at::TIMESTAMP_TZ AS created_datetime,
    calls.call_spotlight
  FROM calls
  LEFT JOIN LATERAL FLATTEN(input => calls.call_spotlight:action_items) AS spotlight_action
  WHERE spotlight_action.value:text IS NOT NULL
  
  UNION ALL
  
  -- Action items from comments with action-related tags
  SELECT 
    calls.conversation_id::NUMBER AS call_id,
    comments.comment AS snippet,
    'comment_action' AS action_item_source,
    calls.conversation_key,
    comments.user_id,
    comments.created_datetime,
    calls.call_spotlight
  FROM calls
  INNER JOIN comments 
    ON calls.conversation_key = comments.conversation_key
  WHERE (
    comments.comment ILIKE '%action%' 
    OR comments.comment ILIKE '%todo%' 
    OR comments.comment ILIKE '%follow up%'
    OR comments.comment ILIKE '%next step%'
    OR ARRAY_SIZE(ARRAY_INTERSECTION(comments.tags, ARRAY_CONSTRUCT('action', 'todo', 'follow-up'))) > 0
  )
),

-- Get user information for action item assignment
users AS (
  SELECT 
    user_id,
    first_name,
    last_name,
    email_address
  FROM {{ ref('gong_cloud_users_source') }}
  WHERE NOT is_deleted
),

enriched_action_items AS (
  SELECT
    -- Core identifiers (mapping to original gong_call_content_action_item_source structure)
    ai.call_id,
    ai.snippet,
    
    -- Additional enriched fields from Gong Data Cloud
    ai.conversation_key,
    ai.action_item_source,
    ai.user_id AS assigned_user_id,
    ai.created_datetime AS action_created_at,
    
    -- User information for assigned user
    u.first_name AS assigned_user_first_name,
    u.last_name AS assigned_user_last_name,
    u.email_address AS assigned_user_email,
    
    -- Action item categorization (basic keyword-based)
    CASE 
      WHEN ai.snippet ILIKE '%follow up%' THEN 'Follow Up'
      WHEN ai.snippet ILIKE '%send%' THEN 'Send'
      WHEN ai.snippet ILIKE '%schedule%' THEN 'Schedule'
      WHEN ai.snippet ILIKE '%review%' THEN 'Review'
      WHEN ai.snippet ILIKE '%prepare%' THEN 'Prepare'
      ELSE 'General'
    END AS action_category,
    
    -- Priority estimation (basic keyword-based)
    CASE 
      WHEN ai.snippet ILIKE '%urgent%' OR ai.snippet ILIKE '%asap%' THEN 'High'
      WHEN ai.snippet ILIKE '%soon%' OR ai.snippet ILIKE '%priority%' THEN 'Medium'
      ELSE 'Normal'
    END AS estimated_priority,
    
    -- Metadata
    COALESCE(ai.created_datetime, CURRENT_TIMESTAMP) AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM call_action_items ai
  LEFT JOIN users u 
    ON ai.user_id = u.user_id
  WHERE ai.snippet IS NOT NULL
)

SELECT * FROM enriched_action_items

-- Note: This model makes assumptions about the call_spotlight JSON structure
-- and uses keyword-based detection for action items in comments.
-- The actual implementation would need to be adjusted based on the specific format
-- of the data and business requirements for action item identification.