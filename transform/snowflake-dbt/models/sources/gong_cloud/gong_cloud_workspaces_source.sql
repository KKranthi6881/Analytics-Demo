WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','workspaces') }}
),

renamed AS (
  SELECT
    name::VARCHAR AS workspace_name,
    workspace_id::VARCHAR AS workspace_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
)

SELECT * FROM renamed