WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','interaction_stats') }}
),

renamed AS (
  SELECT
    call_id::VARCHAR AS call_id,
    talk_ratio::NUMBER AS talk_ratio,
    longest_monologue::FLOAT AS longest_monologue,
    longest_customer_story::FLOAT AS longest_customer_story,
    interactivity::FLOAT AS interactivity,
    patience::FLOAT AS patience,
    call_owner::VARCHAR AS call_owner,
    question_rate::NUMBER AS question_rate,
    conversation_key::VARCHAR AS conversation_key,
    user_id::VARCHAR AS user_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
)

SELECT * FROM renamed