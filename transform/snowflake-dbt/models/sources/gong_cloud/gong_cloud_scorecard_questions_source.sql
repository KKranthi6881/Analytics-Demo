WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','scorecard_questions') }}
),

renamed AS (
  SELECT
    scorecard_name::VARCHAR AS scorecard_name,
    workspace_id::VARCHAR AS workspace_id,
    scorecard_is_enabled::BOOLEAN AS is_scorecard_enabled,
    scorecard_modified_by_user_id::VARCHAR AS scorecard_modified_by_user_id,
    scorecard_created_datetime::TIMESTAMP_TZ AS scorecard_created_at,
    scorecard_modified_datetime::TIMESTAMP_TZ AS scorecard_modified_at,
    question_text::VARCHAR AS question_text,
    question_type::VARCHAR AS question_type,
    question_max_range::NUMBER AS question_max_range,
    question_min_range::NUMBER AS question_min_range,
    question_is_overall_score::BOOLEAN AS is_question_overall_score,
    question_response_options::VARIANT AS question_response_options,
    question_modified_by_user_id::VARCHAR AS question_modified_by_user_id,
    question_created_datetime::TIMESTAMP_TZ AS question_created_at,
    question_modified_datetime::TIMESTAMP_TZ AS question_modified_at,
    source::VARCHAR AS scorecard_question_source,
    question_id::VARCHAR AS question_id,
    row_id::VARCHAR AS row_id,
    scorecard_id::VARCHAR AS scorecard_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE scorecard_created_datetime >= DATEADD('YEAR', -1, GETDATE())
 
)

SELECT * FROM renamed