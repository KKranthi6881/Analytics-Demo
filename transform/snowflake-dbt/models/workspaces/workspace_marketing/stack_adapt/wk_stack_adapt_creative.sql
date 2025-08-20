WITH source AS (
  SELECT *
  FROM {{ ref('creative_source') }}
)

SELECT * FROM source