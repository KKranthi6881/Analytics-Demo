WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_bid_factor_source') }}
)

SELECT * FROM source