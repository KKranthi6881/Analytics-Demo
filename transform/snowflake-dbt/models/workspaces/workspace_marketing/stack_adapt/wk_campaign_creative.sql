{{ config(
    alias='wk_campaign_creative',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('campaign_creative_source') }}
)

SELECT * FROM source