WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','user_crm_ids') }}
),

renamed AS (
  SELECT
    crm_user_id::VARCHAR AS crm_user_id,
    user_id::VARCHAR AS user_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
)

SELECT * FROM renamed