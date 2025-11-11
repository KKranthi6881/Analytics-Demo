WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','calls') }}
),

renamed AS (
  SELECT
    title::VARCHAR,
    planned_start_datetime::TIMESTAMP_TZ AS planned_start_at,
    planned_end_datetime::TIMESTAMP_TZ AS planned_end_at,
    is_private::BOOLEAN,
    disposition::VARCHAR,
    phone_number::VARCHAR,
    browser_duration_sec::FLOAT AS browser_duration_seconds,
    presentation_duration_sec::FLOAT AS presentation_duration_seconds,
    webcam_owner_duration_sec::FLOAT AS webcam_owner_duration_seconds,
    webcam_non_company_duration_sec::FLOAT AS webcam_non_company_duration_seconds,
    question_company_count::NUMBER,
    question_non_company_count::NUMBER,
    call_spotlight_type::VARCHAR,
    call_spotlight_brief::VARCHAR,
    call_spotlight_automatic_disposition::VARCHAR,
    call_spotlight_outcome::VARCHAR,
    call_spotlight_next_steps::VARCHAR,
    call_spotlight::VARIANT as call_spotlight,
    call_spotlight_key_points::ARRAY,
    provider_unique_id::VARCHAR,
    conversation_key::VARCHAR as conversation_key,
    call_url::VARCHAR,
    row_id::VARCHAR as row_id,
    conversation_id::VARCHAR as conversation_id,
    direction::VARCHAR,
    effective_start_datetime::TIMESTAMP_TZ AS effective_start_at,
    owner_id::VARCHAR,
    scope::VARCHAR,
    status::VARCHAR,
    workspace_id::VARCHAR,
    source_system::VARCHAR,
    is_deleted::BOOLEAN,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE effective_start_datetime >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed