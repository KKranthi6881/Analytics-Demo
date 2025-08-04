WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_targeting_geolocation_source') }}
)

SELECT * FROM source