WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','scorecard_answers') }}
),

renamed AS (
  SELECT
    workspace_id::VARCHAR,
    scorecard_name::VARCHAR,
    gave_scorecard_user_id::VARCHAR,
    received_scorecard_user_id::VARCHAR,
    answer_created_datetime::TIMESTAMP_TZ AS answer_created_at,
    last_published_datetime::TIMESTAMP_TZ AS last_published_at,
    accessible_to::VARCHAR,
    question_text::VARCHAR,
    question_id::VARCHAR,
    question_type::VARCHAR,
    question_min_range::NUMBER,
    question_max_range::NUMBER,
    question_is_overall_score::BOOLEAN AS is_question_overall_score,
    answer_score::NUMBER,
    answer_text::VARCHAR,
    question_response_options::VARIANT,
    answer_selected_options::ARRAY,
    answer_not_applicable::BOOLEAN AS is_answer_not_applicable,
    conversation_key::VARCHAR,
    answer_id::VARCHAR,
    row_id::VARCHAR as row_id,
    scorecard_id::VARCHAR,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE answer_created_at >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed