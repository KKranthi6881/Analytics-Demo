WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','user_conversation_gong_activities') }}
),

renamed AS (
  SELECT
    conversation_key::STRING                        AS conversation_key,
    user_id::STRING                                 AS user_id,
    gong_activity_datetime::TIMESTAMP_TZ            AS gong_activity_datetime,
    gong_activity_type::STRING                      AS gong_activity_type,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed