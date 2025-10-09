WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','interaction_stats') }}
),

renamed AS (
  SELECT
    call_id::STRING                                 AS call_id,
    talk_ratio::NUMBER                              AS talk_ratio,
    longest_monologue::FLOAT                        AS longest_monologue,
    longest_customer_story::FLOAT                   AS longest_customer_story,
    interactivity::FLOAT                            AS interactivity,
    patience::FLOAT                                 AS patience,
    call_owner::STRING                              AS call_owner,
    question_rate::NUMBER                           AS question_rate,
    conversation_key::STRING                        AS conversation_key,
    user_id::STRING                                 AS user_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed