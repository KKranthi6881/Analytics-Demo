WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','conversation_trackers') }}
),

renamed AS (
  SELECT
    workspace_id::STRING                            AS workspace_id,
    count::NUMBER                                   AS count,
    conversation_key::STRING                        AS conversation_key,
    tracker_id::STRING                              AS tracker_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed