WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_audience_ab_source') }}
)

SELECT * FROM source