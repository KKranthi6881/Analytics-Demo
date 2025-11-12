WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','comments') }}
),

renamed AS (
  SELECT
    user_id::VARCHAR,
    time_in_call_sec::NUMBER AS time_in_call_seconds,
    created_datetime::TIMESTAMP_TZ AS created_at,
    comment::VARCHAR,
    mentions::ARRAY,
    tags::ARRAY,
    reply_to_comment_id::VARCHAR,
    conversation_key::VARCHAR,
    row_id::VARCHAR AS row_id,
    comment_id::VARCHAR,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE created_datetime >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed