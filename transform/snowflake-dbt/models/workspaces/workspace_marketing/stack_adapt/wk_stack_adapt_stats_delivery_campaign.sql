WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_campaign_source') }}
)

SELECT * FROM source