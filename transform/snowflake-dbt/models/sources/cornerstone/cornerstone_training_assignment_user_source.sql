{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','training_assignment_user')
  QUALIFY ROW_NUMBER() OVER (PARTITION BY pu_proxy_id, pu_user_id ORDER BY _fivetran_synced DESC) = 1
  }}
),

renamed AS (
  SELECT
    pu_proxy_id::NUMBER                       AS pu_proxy_id,
    pu_user_id::NUMBER                        AS pu_user_id,
    _fivetran_deleted::BOOLEAN                AS _fivetran_deleted,
    pu_object_id::VARCHAR                     AS pu_object_id,
    _fivetran_synced::TIMESTAMP               AS _fivetran_synced,
    pu_is_dymanic_remove::BOOLEAN             AS pu_is_dymanic_remove
  FROM source
)

SELECT * FROM renamed