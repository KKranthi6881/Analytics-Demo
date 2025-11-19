WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','comments') }}
),

renamed AS (
  SELECT
    user_id::VARCHAR AS user_id,
    time_in_call_sec::NUMBER AS time_in_call_seconds,
    created_datetime::TIMESTAMP_TZ AS created_at,
    comment::VARCHAR AS comment_text,
    mentions::ARRAY AS comment_mentions,
    tags::ARRAY AS comment_tags,
    reply_to_comment_id::VARCHAR AS reply_to_comment_id,
    conversation_key::VARCHAR AS conversation_key,
    row_id::VARCHAR AS row_id,
    comment_id::VARCHAR AS comment_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE created_datetime >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed