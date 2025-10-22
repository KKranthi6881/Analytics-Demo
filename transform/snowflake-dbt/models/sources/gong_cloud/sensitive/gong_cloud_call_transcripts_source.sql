WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','call_transcripts') }}
),

renamed AS (
  SELECT
    transcript::VARIANT AS transcript,
    conversation_key::VARCHAR AS conversation_key,
    workspace_id::VARCHAR AS workspace_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed