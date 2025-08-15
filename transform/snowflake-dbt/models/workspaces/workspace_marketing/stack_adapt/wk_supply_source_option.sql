WITH source AS (
  SELECT *
  FROM {{ ref('supply_source_option_source') }}
)

SELECT * FROM source