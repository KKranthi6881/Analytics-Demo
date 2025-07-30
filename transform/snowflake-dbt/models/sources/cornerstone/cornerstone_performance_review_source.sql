{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','performance_review') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY user_id, user_task_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    user_id::NUMBER                           AS user_id,
    user_task_id::NUMBER                      AS task_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed