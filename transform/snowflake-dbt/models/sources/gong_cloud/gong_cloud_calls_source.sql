WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','calls') }}
),

renamed AS (
  SELECT
    title::VARCHAR AS call_title,
    planned_start_datetime::TIMESTAMP_TZ AS planned_start_at,
    planned_end_datetime::TIMESTAMP_TZ AS planned_end_at,
    is_private::BOOLEAN AS is_private,
    disposition::VARCHAR AS call_disposition,
    phone_number::VARCHAR AS call_phone_number,
    browser_duration_sec::FLOAT AS browser_duration_seconds,
    presentation_duration_sec::FLOAT AS presentation_duration_seconds,
    webcam_owner_duration_sec::FLOAT AS webcam_owner_duration_seconds,
    webcam_non_company_duration_sec::FLOAT AS webcam_non_company_duration_seconds,
    question_company_count::NUMBER AS question_company_count,
    question_non_company_count::NUMBER AS question_non_company_count,
    call_spotlight_type::VARCHAR AS call_spotlight_type,
    call_spotlight_brief::VARCHAR AS call_spotlight_brief,
    call_spotlight_automatic_disposition::VARCHAR AS call_spotlight_automatic_disposition,
    call_spotlight_outcome::VARCHAR AS call_spotlight_outcome,
    call_spotlight_next_steps::VARCHAR AS call_spotlight_next_steps,
    call_spotlight::VARIANT AS call_spotlight,
    call_spotlight_key_points::ARRAY AS call_spotlight_key_points,
    provider_unique_id::VARCHAR AS provider_unique_id,
    conversation_key::VARCHAR AS conversation_key,
    call_url::VARCHAR AS call_url,
    row_id::VARCHAR AS row_id,
    conversation_id::VARCHAR AS conversation_id,
    direction::VARCHAR AS call_direction,
    effective_start_datetime::TIMESTAMP_TZ AS effective_start_at,
    owner_id::VARCHAR AS owner_id,
    scope::VARCHAR AS call_scope,
    status::VARCHAR AS call_status,
    workspace_id::VARCHAR AS workspace_id,
    source_system::VARCHAR AS source_system,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE effective_start_datetime >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed