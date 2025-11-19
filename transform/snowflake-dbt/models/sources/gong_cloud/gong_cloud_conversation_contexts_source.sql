WITH source AS (

  SELECT *
  FROM {{ source('gong_cloud','conversation_contexts') }}

), call_dates AS (
  -- Required to retrieve the dates that the transcripts are for.
  SELECT DISTINCT
    conversation_key, 
    effective_start_datetime    
  FROM  {{ source('gong_cloud','calls') }}
  WHERE effective_start_datetime >= DATEADD('YEAR', -1, GETDATE())

), renamed AS (

  SELECT
    fields_snapshot::VARIANT AS fields_snapshot,
    mapped_fields_snapshot::VARIANT AS mapped_fields_snapshot,
    real_run_time::TIMESTAMP_TZ AS conversation_context_real_run_at,
    source.conversation_key::VARCHAR AS conversation_key,
    object_id::VARCHAR AS object_id,
    object_type::VARCHAR AS object_type,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  INNER JOIN call_dates ON call_dates.conversation_key = source.conversation_key
)

SELECT * FROM renamed