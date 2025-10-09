WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','conversations') }}
),

renamed AS (
  SELECT
    workspace_ids::ARRAY                            AS workspace_ids,
    conversation_type::STRING                       AS conversation_type,
    conversation_datetime::TIMESTAMP_TZ             AS conversation_datetime,
    conversation_key::STRING                        AS conversation_key,
    row_id::STRING                                  AS row_id,
    conversation_id::STRING                         AS conversation_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed