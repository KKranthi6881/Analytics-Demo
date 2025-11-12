WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','workspaces') }}
),

renamed AS (
  SELECT
    name::VARCHAR,
    workspace_id::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
)

SELECT * FROM renamed