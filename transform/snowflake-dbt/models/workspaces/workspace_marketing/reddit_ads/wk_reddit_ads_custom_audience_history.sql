WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_custom_audience_history_source') }}
)

SELECT * FROM source