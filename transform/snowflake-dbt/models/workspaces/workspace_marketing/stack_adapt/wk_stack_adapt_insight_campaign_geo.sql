WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_geo_source') }}
)

SELECT * FROM source