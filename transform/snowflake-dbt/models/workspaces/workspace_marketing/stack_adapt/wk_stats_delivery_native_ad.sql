WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_native_ad_source') }}
)

SELECT * FROM source