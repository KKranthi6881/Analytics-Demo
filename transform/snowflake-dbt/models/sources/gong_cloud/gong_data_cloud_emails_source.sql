WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','emails') }}
),

renamed AS (
  SELECT
    conversation_id::STRING                         AS conversation_id,
    is_auto_submitted::BOOLEAN                      AS is_auto_submitted,
    auto_submitted_type::STRING                     AS auto_submitted_type,
    is_meeting_invite::BOOLEAN                      AS is_meeting_invite,
    direction::STRING                               AS direction,
    ooo_return_date::DATE                           AS ooo_return_date,
    sent_datetime::TIMESTAMP_TZ                     AS sent_datetime,
    workspace_ids::ARRAY                            AS workspace_ids,
    conversation_key::STRING                        AS conversation_key,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed