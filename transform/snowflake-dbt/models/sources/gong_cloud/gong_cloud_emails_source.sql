WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','emails') }}
),

renamed AS (
  SELECT
    conversation_id::VARCHAR AS conversation_id,
    is_auto_submitted::BOOLEAN AS is_auto_submitted,
    auto_submitted_type::VARCHAR AS auto_submitted_type,
    is_meeting_invite::BOOLEAN AS is_meeting_invite,
    direction::VARCHAR AS email_direction,
    ooo_return_date::DATE AS ooo_return_date,
    sent_datetime::TIMESTAMP_TZ AS sent_at,
    workspace_ids::ARRAY AS workspace_ids,
    conversation_key::VARCHAR AS conversation_key,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE sent_datetime >= DATEADD('YEAR', -1, GETDATE())

  
)

SELECT * FROM renamed