{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','curriculum') 
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
  }}
),

renamed AS (
  SELECT
    id::VARCHAR                               AS id,
    _fivetran_deleted::BOOLEAN                AS _fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS _fivetran_synced
  FROM source
)

SELECT * FROM renamed