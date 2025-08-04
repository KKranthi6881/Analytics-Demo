WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_targeting_device_source') }}
)

SELECT * FROM source