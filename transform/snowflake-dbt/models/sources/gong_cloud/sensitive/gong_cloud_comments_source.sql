WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','comments') }}
),

renamed AS (
  SELECT
    user_id::VARCHAR AS user_id,
    time_in_call_sec::NUMBER AS time_in_call_sec,
    created_datetime::TIMESTAMP_TZ AS created_datetime,
    comment::VARCHAR AS comment,
    mentions::ARRAY AS mentions,
    tags::ARRAY AS tags,
    reply_to_comment_id::VARCHAR AS reply_to_comment_id,
    conversation_key::VARCHAR AS conversation_key,
    row_id::VARCHAR AS row_id,
    comment_id::VARCHAR AS comment_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed