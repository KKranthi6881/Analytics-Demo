{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','training_curricula') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at,
    section_object_id::VARCHAR                AS training_curricula_section_object_id,
    child_object_id::VARCHAR                  AS training_curricula_child_object_id,
    object_id::VARCHAR                        AS training_curricula_object_id,
    version::FLOAT                            AS training_curricula_version
  FROM source
)

SELECT * FROM renamed