WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','scorecard_answers') }}
),

renamed AS (
  SELECT
    workspace_id::STRING                            AS workspace_id,
    scorecard_name::STRING                          AS scorecard_name,
    gave_scorecard_user_id::STRING                  AS gave_scorecard_user_id,
    received_scorecard_user_id::STRING              AS received_scorecard_user_id,
    answer_created_datetime::TIMESTAMP_TZ           AS answer_created_datetime,
    last_published_datetime::TIMESTAMP_TZ           AS last_published_datetime,
    accessible_to::STRING                           AS accessible_to,
    question_text::STRING                           AS question_text,
    question_id::STRING                             AS question_id,
    question_type::STRING                           AS question_type,
    question_min_range::NUMBER                      AS question_min_range,
    question_max_range::NUMBER                      AS question_max_range,
    question_is_overall_score::BOOLEAN              AS question_is_overall_score,
    answer_score::NUMBER                            AS answer_score,
    answer_text::STRING                             AS answer_text,
    question_response_options::VARIANT              AS question_response_options,
    answer_selected_options::ARRAY                  AS answer_selected_options,
    answer_not_applicable::BOOLEAN                  AS answer_not_applicable,
    conversation_key::STRING                        AS conversation_key,
    answer_id::STRING                               AS answer_id,
    row_id::STRING                                  AS row_id,
    scorecard_id::STRING                            AS scorecard_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed