WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','comments') }}
),

renamed AS (
  SELECT
    user_id::STRING                                 AS user_id,
    time_in_call_sec::NUMBER                        AS time_in_call_sec,
    created_datetime::TIMESTAMP_TZ                  AS created_datetime,
    comment::STRING                                 AS comment,
    mentions::ARRAY                                 AS mentions,
    tags::ARRAY                                     AS tags,
    reply_to_comment_id::STRING                     AS reply_to_comment_id,
    conversation_key::STRING                        AS conversation_key,
    row_id::STRING                                  AS row_id,
    comment_id::STRING                              AS comment_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed