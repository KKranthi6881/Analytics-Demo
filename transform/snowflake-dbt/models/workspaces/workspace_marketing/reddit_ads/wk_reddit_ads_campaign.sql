WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_campaign_source') }}
)

SELECT * FROM source