WITH source AS (

  SELECT *
  FROM {{ source('gong_cloud','interaction_stats') }}

), call_dates AS (
  -- Required to retrieve the dates that the transcripts are for.
  SELECT DISTINCT
    conversation_key, 
    effective_start_datetime    
  FROM  {{ source('gong_cloud','calls') }}
  WHERE effective_start_datetime >= DATEADD('YEAR', -1, GETDATE())

), renamed AS (

  SELECT
    call_id::VARCHAR,
    talk_ratio::NUMBER,
    longest_monologue::FLOAT,
    longest_customer_story::FLOAT,
    interactivity::FLOAT,
    patience::FLOAT,
    call_owner::VARCHAR,
    question_rate::NUMBER,
    source.conversation_key::VARCHAR,
    user_id::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  INNER JOIN call_dates ON call_dates.conversation_key = source.conversation_key
)

SELECT * FROM renamed