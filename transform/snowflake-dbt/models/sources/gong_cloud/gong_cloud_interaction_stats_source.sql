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
    call_id::VARCHAR AS call_id,
    talk_ratio::NUMBER AS interaction_talk_ratio,
    longest_monologue::FLOAT AS interaction_longest_monologue,
    longest_customer_story::FLOAT AS interaction_longest_customer_story,
    interactivity::FLOAT AS interaction_interactivity,
    patience::FLOAT AS interaction_patience,
    call_owner::VARCHAR AS call_owner,
    question_rate::NUMBER AS interaction_question_rate,
    source.conversation_key::VARCHAR AS conversation_key,
    user_id::VARCHAR AS user_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  INNER JOIN call_dates ON call_dates.conversation_key = source.conversation_key
)

SELECT * FROM renamed