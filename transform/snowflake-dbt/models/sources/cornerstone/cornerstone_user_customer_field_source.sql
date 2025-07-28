{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','user_customer_field')
  QUALIFY ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY _fivetran_synced DESC) = 1

  }}
),

renamed AS (
  SELECT
    user_id::NUMBER                           AS user_id,
    _fivetran_deleted::BOOLEAN                AS _fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS _fivetran_synced,
    warehouse_user_custom_field_user_id::NUMBER AS warehouse_user_custom_field_user_id,
    user_custom_field_00058::VARCHAR          AS user_custom_field_00058,
    user_custom_field_00059::VARCHAR          AS user_custom_field_00059,
    user_custom_field_00056::VARCHAR          AS user_custom_field_00056,
    user_custom_field_00057::VARCHAR          AS user_custom_field_00057,
    user_custom_field_00055::VARCHAR          AS user_custom_field_00055,
    last_touched_date_utc::TIMESTAMP          AS last_touched_date_utc,
    user_custom_field_00060::VARCHAR          AS user_custom_field_00060,
    user_custom_field_00015::VARCHAR          AS user_custom_field_00015
  FROM source
)

SELECT * FROM renamed