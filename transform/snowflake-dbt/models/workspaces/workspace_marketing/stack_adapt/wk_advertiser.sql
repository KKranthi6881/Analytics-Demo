WITH source AS (
  SELECT *
  FROM {{ ref('advertiser_source') }}
)

SELECT * FROM source