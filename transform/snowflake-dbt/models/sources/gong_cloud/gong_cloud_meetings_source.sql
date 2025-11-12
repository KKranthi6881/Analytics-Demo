WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','meetings') }}
),

renamed AS (
  SELECT
    type::VARCHAR,
    conversation_id::VARCHAR,
    workspace_ids::ARRAY,
    call_id::VARCHAR,
    call_conversation_key::VARCHAR,
    created_datetime::TIMESTAMP_TZ AS created_at,
    modified_datetime::TIMESTAMP_TZ AS modified_at,
    start_datetime::TIMESTAMP_TZ AS started_at,
    end_datetime::TIMESTAMP_TZ AS ended_at,
    organizer_user_id::NUMBER,
    title::VARCHAR,
    is_canceled::BOOLEAN,
    is_recurring::BOOLEAN,
    is_internal::BOOLEAN,
    is_all_day::BOOLEAN,
    conversation_key::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE created_at >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed