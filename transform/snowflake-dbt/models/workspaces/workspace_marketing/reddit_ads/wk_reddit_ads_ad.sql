WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_ad_source') }}
)

SELECT * FROM source