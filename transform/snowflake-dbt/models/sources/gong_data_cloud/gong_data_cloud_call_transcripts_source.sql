WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','call_transcripts') }}
),

renamed AS (
  SELECT
    transcript::VARIANT                             AS transcript,
    conversation_key::STRING                        AS conversation_key,
    workspace_id::STRING                            AS workspace_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed