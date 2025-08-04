WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_targeting_custom_audience_source') }}
)

SELECT * FROM source