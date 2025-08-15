WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_supply_source_source') }}
)

SELECT * FROM source