WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','calls') }}
),

renamed AS (
  SELECT
    title::STRING                                   AS title,
    planned_start_datetime::TIMESTAMP_TZ            AS planned_start_datetime,
    planned_end_datetime::TIMESTAMP_TZ              AS planned_end_datetime,
    is_private::BOOLEAN                             AS is_private,
    disposition::STRING                             AS disposition,
    phone_number::STRING                            AS phone_number,
    browser_duration_sec::FLOAT                     AS browser_duration_sec,
    presentation_duration_sec::FLOAT                AS presentation_duration_sec,
    webcam_owner_duration_sec::FLOAT                AS webcam_owner_duration_sec,
    webcam_non_company_duration_sec::FLOAT          AS webcam_non_company_duration_sec,
    question_company_count::NUMBER                  AS question_company_count,
    question_non_company_count::NUMBER              AS question_non_company_count,
    call_spotlight_type::STRING                     AS call_spotlight_type,
    call_spotlight_brief::STRING                    AS call_spotlight_brief,
    call_spotlight_automatic_disposition::STRING    AS call_spotlight_automatic_disposition,
    call_spotlight_outcome::STRING                  AS call_spotlight_outcome,
    call_spotlight_next_steps::STRING               AS call_spotlight_next_steps,
    call_spotlight::VARIANT                         AS call_spotlight,
    call_spotlight_key_points::ARRAY                AS call_spotlight_key_points,
    provider_unique_id::STRING                      AS provider_unique_id,
    conversation_key::STRING                        AS conversation_key,
    call_url::STRING                                AS call_url,
    row_id::STRING                                  AS row_id,
    conversation_id::STRING                         AS conversation_id,
    direction::STRING                               AS direction,
    effective_start_datetime::TIMESTAMP_TZ          AS effective_start_datetime,
    owner_id::STRING                                AS owner_id,
    scope::STRING                                   AS scope,
    status::STRING                                  AS status,
    workspace_id::STRING                            AS workspace_id,
    source_system::STRING                           AS source_system,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed