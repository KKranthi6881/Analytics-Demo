{{ config(
    alias='wk_campaign_supply_source_option',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('campaign_supply_source_option_source') }}
)

SELECT * FROM source