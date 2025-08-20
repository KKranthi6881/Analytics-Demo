WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_geo_source') }}
)

SELECT * FROM source