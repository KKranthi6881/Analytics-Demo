WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','scorecard_questions') }}
),

renamed AS (
  SELECT
    scorecard_name::STRING                          AS scorecard_name,
    workspace_id::STRING                            AS workspace_id,
    scorecard_is_enabled::BOOLEAN                   AS scorecard_is_enabled,
    scorecard_modified_by_user_id::STRING           AS scorecard_modified_by_user_id,
    scorecard_created_datetime::TIMESTAMP_TZ        AS scorecard_created_datetime,
    scorecard_modified_datetime::TIMESTAMP_TZ       AS scorecard_modified_datetime,
    question_text::STRING                           AS question_text,
    question_type::STRING                           AS question_type,
    question_max_range::NUMBER                      AS question_max_range,
    question_min_range::NUMBER                      AS question_min_range,
    question_is_overall_score::BOOLEAN              AS question_is_overall_score,
    question_response_options::VARIANT              AS question_response_options,
    question_modified_by_user_id::STRING            AS question_modified_by_user_id,
    question_created_datetime::TIMESTAMP_TZ         AS question_created_datetime,
    question_modified_datetime::TIMESTAMP_TZ        AS question_modified_datetime,
    source::STRING                                  AS source,
    question_id::STRING                             AS question_id,
    row_id::STRING                                  AS row_id,
    scorecard_id::STRING                            AS scorecard_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_NTZ            AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed