{{
  config(
    materialized='table',
    description='Enriched tracker data recreated from Gong Cloud sources to replace gong_tracker_source'
  )
}}

WITH trackers AS (
  SELECT *
  FROM {{ ref('gong_cloud_trackers_source') }}
  WHERE NOT is_deleted
),

-- Get tracker usage statistics from conversation_trackers
tracker_usage AS (
  SELECT 
    tracker_id,
    COUNT(*) AS usage_count,
    SUM(count) AS total_mentions,
    MIN(etl_modified_datetime) AS first_used,
    MAX(etl_modified_datetime) AS last_used
  FROM {{ ref('gong_cloud_conversation_trackers_source') }}
  WHERE NOT is_deleted
  GROUP BY tracker_id
),

-- Get workspace information
workspaces AS (
  SELECT *
  FROM {{ ref('gong_cloud_workspaces_source') }}
  WHERE NOT is_deleted
),

enriched_trackers AS (
  SELECT
    -- Core identifiers (mapping to original gong_tracker_source structure)
    t.tracker_id::NUMBER AS tracker_id,
    
    -- Tracker details
    t.name AS tracker_name,
    t.tracker_type,
    t.keywords,
    t.workspace_id,
    
    -- Fields that would need to be derived or have default values
    -- (these were in original gong_tracker_source but not directly available in gong_cloud)
    'both' AS affiliation,  -- Default value, would need business logic to determine
    CURRENT_TIMESTAMP AS created_at,  -- Placeholder, actual creation date not available
    FALSE AS part_of_question,  -- Default value, would need analysis to determine
    NULL AS said_at_interval,  -- Not available in gong_data_cloud
    NULL AS creator_user_id,  -- Not available in gong_cloud
    NULL AS said_at,  -- Not available in gong_cloud
    CURRENT_TIMESTAMP AS updated_at,  -- Placeholder
    t.keywords AS filter_query,  -- Using keywords as filter query
    NULL AS updater_user_id,  -- Not available in gong_cloud
    
    -- Additional enriched fields from Gong Cloud
    workspaces.name AS workspace_name,
    
    -- Usage statistics
    COALESCE(usage.usage_count, 0) AS conversation_count,
    COALESCE(usage.total_mentions, 0) AS total_mentions,
    usage.first_used,
    usage.last_used,
    
    -- Metadata
    t.etl_modified_datetime AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM trackers t
  LEFT JOIN tracker_usage usage 
    ON t.tracker_id = usage.tracker_id
  LEFT JOIN workspaces 
    ON t.workspace_id = workspaces.workspace_id
)

SELECT * FROM enriched_trackers