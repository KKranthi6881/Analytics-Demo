WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_campaign_group_source') }}
)

SELECT * FROM source