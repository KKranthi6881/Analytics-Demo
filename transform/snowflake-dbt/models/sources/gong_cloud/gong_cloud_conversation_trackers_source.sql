WITH source AS (
 SELECT *
 FROM {{ source('gong_cloud','conversation_trackers') }}
),

renamed AS (
 SELECT
   workspace_id::VARCHAR AS workspace_id,
   count::NUMBER AS count,
   conversation_key::VARCHAR AS conversation_key,
   tracker_id::VARCHAR AS tracker_id,
   row_id::VARCHAR AS row_id,
   is_deleted::BOOLEAN AS is_deleted,
   etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_datetime
 FROM source
)

SELECT * FROM renamed                                                      