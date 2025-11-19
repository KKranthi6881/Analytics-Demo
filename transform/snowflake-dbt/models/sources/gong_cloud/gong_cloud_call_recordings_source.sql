WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','call_recordings') }}
),

renamed AS (
  SELECT
    duration::NUMBER AS duration_seconds,
    start_datetime::TIMESTAMP_TZ AS started_at,
    end_timetime::TIMESTAMP_TZ AS ended_at,
    media_type::VARCHAR AS recording_media_type,
    language::VARCHAR AS recording_language,
    conversation_key::VARCHAR AS conversation_key,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE started_at >= DATEADD('YEAR', -1, GETDATE())
 
)

SELECT * FROM renamed