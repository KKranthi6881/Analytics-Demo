{{ config(
    alias='wk_insight_campaign_group_bid_factor',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_bid_factor_source') }}
)

SELECT * FROM source