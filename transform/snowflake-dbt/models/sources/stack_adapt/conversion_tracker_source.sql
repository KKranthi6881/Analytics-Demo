{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'conversion_tracker') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS conversion_tracker_id,
    name::VARCHAR                             AS conversion_tracker_name,
    user_id::NUMBER                           AS conversion_tracker_user_id,
    conv_type::VARCHAR                        AS conversion_tracker_type,
    count_type::VARCHAR                       AS conversion_tracker_count_type,
    description::VARCHAR                      AS conversion_tracker_description,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed