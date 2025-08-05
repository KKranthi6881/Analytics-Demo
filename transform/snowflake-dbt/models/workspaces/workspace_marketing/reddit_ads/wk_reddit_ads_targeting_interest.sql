WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_targeting_interest_source') }}
)

SELECT * FROM source