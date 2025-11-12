WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','user_crm_ids') }}
),

renamed AS (
  SELECT
    crm_user_id::VARCHAR,
    user_id::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
)

SELECT * FROM renamed