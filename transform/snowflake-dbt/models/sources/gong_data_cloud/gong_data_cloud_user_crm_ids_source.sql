WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','user_crm_ids') }}
),

renamed AS (
  SELECT
    crm_user_id::STRING                             AS crm_user_id,
    user_id::STRING                                 AS user_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed