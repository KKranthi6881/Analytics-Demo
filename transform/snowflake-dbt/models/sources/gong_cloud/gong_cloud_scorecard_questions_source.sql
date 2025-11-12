WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','scorecard_questions') }}
),

renamed AS (
  SELECT
    scorecard_name::VARCHAR,
    workspace_id::VARCHAR,
    scorecard_is_enabled::BOOLEAN AS is_scorecard_enabled,
    scorecard_modified_by_user_id::VARCHAR,
    scorecard_created_datetime::TIMESTAMP_TZ AS scorecard_created_at,
    scorecard_modified_datetime::TIMESTAMP_TZ AS scorecard_modified_at,
    question_text::VARCHAR,
    question_type::VARCHAR,
    question_max_range::NUMBER,
    question_min_range::NUMBER,
    question_is_overall_score::BOOLEAN AS is_question_overall_score,
    question_response_options::VARIANT,
    question_modified_by_user_id::VARCHAR,
    question_created_datetime::TIMESTAMP_TZ AS question_created_at,
    question_modified_datetime::TIMESTAMP_TZ AS question_modified_at,
    source::VARCHAR,
    question_id::VARCHAR,
    row_id::VARCHAR as row_id,
    scorecard_id::VARCHAR,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE scorecard_created_datetime >= DATEADD('YEAR', -1, GETDATE())
 
)

SELECT * FROM renamed