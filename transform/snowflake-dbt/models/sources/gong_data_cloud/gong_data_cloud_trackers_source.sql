WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','trackers') }}
),

renamed AS (
  SELECT
    workspace_id::STRING                            AS workspace_id,
    tracker_type::STRING                            AS tracker_type,
    name::STRING                                    AS name,
    keywords::STRING                                AS keywords,
    tracker_id::STRING                              AS tracker_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed