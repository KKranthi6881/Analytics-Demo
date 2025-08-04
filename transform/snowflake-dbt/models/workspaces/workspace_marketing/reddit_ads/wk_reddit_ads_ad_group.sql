WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_ad_group_source') }}
)

SELECT * FROM source