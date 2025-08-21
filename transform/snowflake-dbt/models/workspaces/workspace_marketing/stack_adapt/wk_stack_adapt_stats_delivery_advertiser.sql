WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_advertiser_source') }}
)

SELECT * FROM source