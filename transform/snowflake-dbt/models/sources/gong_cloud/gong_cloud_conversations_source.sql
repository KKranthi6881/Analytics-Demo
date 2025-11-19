WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','conversations') }}
),

renamed AS (
  SELECT
    workspace_ids::ARRAY AS workspace_ids,
    conversation_type::VARCHAR AS conversation_type,
    conversation_datetime::TIMESTAMP_TZ AS conversation_at,
    conversation_key::VARCHAR AS conversation_key,
    row_id::VARCHAR AS row_id,
    conversation_id::VARCHAR AS conversation_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE conversation_datetime >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed