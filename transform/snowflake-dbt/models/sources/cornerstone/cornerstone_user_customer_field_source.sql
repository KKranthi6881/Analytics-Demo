{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','user_customer_field') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    user_id::NUMBER                             AS user_id,
    _fivetran_deleted::BOOLEAN                  AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP                 AS fivetran_synced_at,
    warehouse_user_custom_field_user_id::NUMBER AS warehouse_user_custom_field_user_id,
    user_custom_field_00058::VARCHAR            AS user_region,
    user_custom_field_00059::VARCHAR            AS user_leader_level_2,
    user_custom_field_00056::VARCHAR            AS user_leader_level_1,
    user_custom_field_00057::VARCHAR            AS user_job_role,
    user_custom_field_00055::VARCHAR            AS user_job_title,
    last_touched_date_utc::TIMESTAMP            AS last_touched_at,
    user_custom_field_00060::VARCHAR            AS user_division
  FROM source
)

SELECT * FROM renamed