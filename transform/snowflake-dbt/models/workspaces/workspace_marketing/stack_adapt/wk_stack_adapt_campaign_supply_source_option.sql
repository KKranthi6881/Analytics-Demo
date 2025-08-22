WITH source AS (
  SELECT *
  FROM {{ ref('campaign_supply_source_option_source') }}
)

SELECT * FROM source