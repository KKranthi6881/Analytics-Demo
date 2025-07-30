{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','training_assignment_user') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY pu_proxy_id, pu_user_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    pu_proxy_id::NUMBER                       AS training_assignment_proxy_id,
    pu_user_id::NUMBER                        AS training_assignment_user_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    pu_object_id::VARCHAR                     AS training_assignment_object_id,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at,
    pu_is_dymanic_remove::BOOLEAN             AS training_assignment_is_dynamic_remove
  FROM source
)

SELECT * FROM renamed