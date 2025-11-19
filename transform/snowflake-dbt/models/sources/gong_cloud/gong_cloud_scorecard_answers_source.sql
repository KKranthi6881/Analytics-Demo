WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','scorecard_answers') }}
),

renamed AS (
  SELECT
    workspace_id::VARCHAR AS workspace_id,
    scorecard_name::VARCHAR AS scorecard_name,
    gave_scorecard_user_id::VARCHAR AS gave_scorecard_user_id,
    received_scorecard_user_id::VARCHAR AS received_scorecard_user_id,
    answer_created_datetime::TIMESTAMP_TZ AS answer_created_at,
    last_published_datetime::TIMESTAMP_TZ AS last_published_at,
    accessible_to::VARCHAR AS scorecard_answer_accessible_to,
    question_text::VARCHAR AS question_text,
    question_id::VARCHAR AS question_id,
    question_type::VARCHAR AS question_type,
    question_min_range::NUMBER AS question_min_range,
    question_max_range::NUMBER AS question_max_range,
    question_is_overall_score::BOOLEAN AS is_question_overall_score,
    answer_score::NUMBER AS answer_score,
    answer_text::VARCHAR AS answer_text,
    question_response_options::VARIANT AS question_response_options,
    answer_selected_options::ARRAY AS answer_selected_options,
    answer_not_applicable::BOOLEAN AS is_answer_not_applicable,
    conversation_key::VARCHAR AS conversation_key,
    answer_id::VARCHAR AS answer_id,
    row_id::VARCHAR AS row_id,
    scorecard_id::VARCHAR AS scorecard_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE answer_created_at >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed