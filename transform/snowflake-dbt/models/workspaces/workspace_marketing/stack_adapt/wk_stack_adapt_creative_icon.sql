WITH source AS (
  SELECT *
  FROM {{ ref('creative_icon_source') }}
)

SELECT * FROM source