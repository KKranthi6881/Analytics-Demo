WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','conversations') }}
),

renamed AS (
  SELECT
    workspace_ids::ARRAY,
    conversation_type::VARCHAR,
    conversation_datetime::TIMESTAMP_TZ AS conversation_at,
    conversation_key::VARCHAR,
    row_id::VARCHAR as row_id,
    conversation_id::VARCHAR,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE conversation_datetime >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed