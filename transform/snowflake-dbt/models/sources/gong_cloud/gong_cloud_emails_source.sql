WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','emails') }}
),

renamed AS (
  SELECT
    conversation_id::VARCHAR,
    is_auto_submitted::BOOLEAN,
    auto_submitted_type::VARCHAR,
    is_meeting_invite::BOOLEAN,
    direction::VARCHAR,
    ooo_return_date::DATE,
    sent_datetime::TIMESTAMP_TZ AS sent_at,
    workspace_ids::ARRAY,
    conversation_key::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE sent_datetime >= DATEADD('YEAR', -1, GETDATE())

  
)

SELECT * FROM renamed