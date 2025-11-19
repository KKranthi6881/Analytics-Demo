WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','trackers') }}
),

renamed AS (

  SELECT
    workspace_id::VARCHAR AS workspace_id,
    tracker_type::VARCHAR AS tracker_type,
    name::VARCHAR AS tracker_name,
    keywords::VARCHAR AS tracker_keywords,
    tracker_id::VARCHAR AS tracker_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  
)

SELECT * FROM renamed