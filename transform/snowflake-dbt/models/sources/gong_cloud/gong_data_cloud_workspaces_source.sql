WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','workspaces') }}
),

renamed AS (
  SELECT
    name::STRING                                    AS name,
    workspace_id::STRING                            AS workspace_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed