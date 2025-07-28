{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','training_curricula')
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
  }}
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS _fivetran_id,
    _fivetran_deleted::BOOLEAN                AS _fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS _fivetran_synced,
    section_object_id::VARCHAR                AS section_object_id,
    child_object_id::VARCHAR                  AS child_object_id,
    object_id::VARCHAR                        AS object_id,
    version::FLOAT                            AS version
  FROM source
)

SELECT * FROM renamed