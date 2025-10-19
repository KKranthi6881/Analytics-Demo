{{
  config(
    materialized='table',
    description='Enriched user data recreated from Gong Cloud sources to replace gong_users_source'
  )
}}

WITH users AS (
  SELECT *
  FROM {{ ref('gong_cloud_users_source') }}
  WHERE NOT is_deleted
),

-- Get CRM ID mappings
user_crm_ids AS (
  SELECT *
  FROM {{ ref('gong_cloud_user_crm_ids_source') }}
  WHERE NOT is_deleted
),

-- Get user activity statistics from gong_usage
user_activity AS (
  SELECT 
    user_id,
    COUNT(*) AS total_activity_days,
    SUM(recorded_calls) AS total_recorded_calls,
    SUM(calls_listened_to) AS total_calls_listened_to,
    SUM(minutes_listened_to_calls) AS total_minutes_listened,
    SUM(reviewed_calls) AS total_reviewed_calls,
    SUM(shared_calls) AS total_shared_calls,
    SUM(commented_on_calls) AS total_commented_calls,
    MAX(usage_date) AS last_activity_date,
    MIN(usage_date) AS first_activity_date
  FROM {{ ref('gong_cloud_gong_usage_source') }}
  WHERE NOT is_deleted
  GROUP BY user_id
),

-- Get conversation participation statistics
user_conversations AS (
  SELECT 
    user_id,
    COUNT(DISTINCT conversation_key) AS total_conversations,
    COUNT(CASE WHEN affiliation = 'Internal' THEN 1 END) AS internal_conversations,
    COUNT(CASE WHEN affiliation = 'External' THEN 1 END) AS external_conversations
  FROM {{ ref('gong_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted AND user_id IS NOT NULL
  GROUP BY user_id
),

enriched_users AS (
  SELECT
    -- Core identifiers (mapping to original gong_users_source structure)
    u.user_id::NUMBER AS user_id,
    
    -- User details
    u.first_name,
    u.last_name,
    u.email_address,
    u.title,
    u.active,
    u.licensed,
    u.time_zone,
    u.locale,
    u.manager_id::NUMBER AS manager_id,
    
    -- Recording and import settings
    u.should_record_web_conference_calls AS gong_connect_enabled,  -- Mapping similar functionality
    NOT u.should_record_web_conference_calls AS prevent_web_conference_recording,
    NOT u.should_sync_emails AS prevent_email_import,
    u.should_import_telephony_calls,
    
    -- Activity statistics (derived from usage data)
    COALESCE(activity.total_recorded_calls, 0) AS web_conferences_recorded,
    COALESCE(activity.total_calls_listened_to, 0) AS emails_imported,  -- Placeholder mapping
    COALESCE(activity.total_reviewed_calls, 0) AS telephony_calls_imported,  -- Placeholder mapping
    COALESCE(conversations.total_conversations, 0) AS non_recorded_meetings_imported,  -- Placeholder mapping
    
    -- Fields that would need default values or business logic
    NULL AS phone_number,  -- Not available in gong_cloud users
    NULL AS extension,  -- Not available in gong_cloud users
    NULL AS meeting_consent_page_url,  -- Not available in gong_cloud users
    
    -- CRM integration
    crm.crm_user_id,
    
    -- Additional enriched fields from Gong Cloud
    u.valid_from_datetime,
    u.valid_to_datetime,
    
    -- Activity statistics
    activity.total_activity_days,
    activity.total_recorded_calls,
    activity.total_calls_listened_to,
    activity.total_minutes_listened,
    activity.total_reviewed_calls,
    activity.total_shared_calls,
    activity.total_commented_calls,
    activity.last_activity_date,
    activity.first_activity_date,
    
    -- Conversation statistics
    conversations.total_conversations,
    conversations.internal_conversations,
    conversations.external_conversations,
    
    -- Timestamps (using valid_from as created date)
    u.valid_from_datetime AS created_at,
    
    -- Metadata
    u.etl_modified_datetime AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM users u
  LEFT JOIN user_crm_ids crm 
    ON u.user_id = crm.user_id
  LEFT JOIN user_activity activity 
    ON u.user_id = activity.user_id
  LEFT JOIN user_conversations conversations 
    ON u.user_id = conversations.user_id
)

SELECT * FROM enriched_users