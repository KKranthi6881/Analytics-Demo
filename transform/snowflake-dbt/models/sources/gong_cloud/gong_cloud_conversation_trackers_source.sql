WITH source AS (
  
  SELECT *
  FROM {{ source('gong_cloud','conversation_trackers') }}

), call_dates AS (
  -- Required to retrieve the dates that the transcripts are for.
  SELECT DISTINCT
    conversation_key, 
    effective_start_datetime    
  FROM  {{ source('gong_cloud','calls') }}
  WHERE effective_start_datetime >= DATEADD('YEAR', -1, GETDATE())

), renamed AS (

  SELECT
    workspace_id::VARCHAR AS workspace_id,
    count::NUMBER AS tracker_count,
    source.conversation_key::VARCHAR AS conversation_key,
    tracker_id::VARCHAR AS tracker_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  INNER JOIN call_dates ON call_dates.conversation_key = source.conversation_key

)

SELECT * FROM renamed