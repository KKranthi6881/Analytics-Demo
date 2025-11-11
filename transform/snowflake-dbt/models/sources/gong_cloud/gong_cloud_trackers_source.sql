WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','trackers') }}
),

renamed AS (

  SELECT
    workspace_id::VARCHAR,
    tracker_type::VARCHAR,
    name::VARCHAR,
    keywords::VARCHAR,
    tracker_id::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  
)

SELECT * FROM renamed