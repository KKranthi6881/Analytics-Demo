WITH users AS (
  SELECT *
  FROM {{ ref('gong_cloud_users_source') }}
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
    COUNT(CASE WHEN participant_affiliation = 'Internal' THEN 1 END) AS internal_conversations,
    COUNT(CASE WHEN participant_affiliation = 'External' THEN 1 END) AS external_conversations
  FROM {{ ref('gong_cloud_conversation_participants_source') }}
  WHERE NOT is_deleted AND user_id IS NOT NULL
  GROUP BY user_id
),

enriched_users AS (
  SELECT
    -- Core identifiers (mapping to original gong_users_source structure)
    users.user_id::NUMBER AS user_id,
    
    -- User details
    users.user_first_name,
    users.user_last_name,
    users.user_email_address,
    users.user_title,
    users.is_active,
    users.is_licensed,
    users.user_time_zone,
    users.user_locale,
    users.manager_id::NUMBER AS manager_id,
    
    -- Recording and import settings
    users.should_record_web_conference_calls AS gong_connect_enabled,  -- Mapping similar functionality
    NOT users.should_record_web_conference_calls AS prevent_web_conference_recording,
    NOT users.should_sync_emails AS prevent_email_import,
    users.should_import_telephony_calls,
    
    -- Activity statistics (derived from usage data)
    COALESCE(user_activity.total_recorded_calls, 0) AS web_conferences_recorded,
    COALESCE(user_activity.total_calls_listened_to, 0) AS emails_imported,  -- Placeholder mapping
    COALESCE(user_activity.total_reviewed_calls, 0) AS telephony_calls_imported,  -- Placeholder mapping
    COALESCE(user_conversations.total_conversations, 0) AS non_recorded_meetings_imported,  -- Placeholder mapping
    
    -- Fields that would need default values or business logic
    NULL AS phone_number,  -- Not available in gong_cloud users
    NULL AS extension,  -- Not available in gong_cloud users
    NULL AS meeting_consent_page_url,  -- Not available in gong_cloud users
    

    -- Additional enriched fields from Gong Cloud
    users.valid_from_at,
    users.valid_to_at,
    
    -- Activity statistics
    user_activity.total_activity_days,
    user_activity.total_recorded_calls,
    user_activity.total_calls_listened_to,
    user_activity.total_minutes_listened,
    user_activity.total_reviewed_calls,
    user_activity.total_shared_calls,
    user_activity.total_commented_calls,
    user_activity.last_activity_date,
    user_activity.first_activity_date,
    
    -- Conversation statistics
    user_conversations.total_conversations,
    user_conversations.internal_conversations,
    user_conversations.external_conversations,
    
    -- Timestamps (using valid_from as created date)
    users.valid_from_at AS created_at,
    
    -- Metadata
    users.etl_modified_at AS _fivetran_synced,
    FALSE AS _fivetran_deleted  -- Since we filter out deleted records
    
  FROM users
  LEFT JOIN user_activity 
    ON users.user_id = user_activity.user_id
  LEFT JOIN user_conversations 
    ON users.user_id = user_conversations.user_id
)

SELECT * FROM enriched_users