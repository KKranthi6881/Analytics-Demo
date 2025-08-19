WITH source AS (
  SELECT *
  FROM {{ ref('creative_data_source') }}
)

SELECT * FROM source