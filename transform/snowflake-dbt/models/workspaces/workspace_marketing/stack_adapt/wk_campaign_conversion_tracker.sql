{{ config(
    alias='wk_campaign_conversion_tracker',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('campaign_conversion_tracker_source') }}
)

SELECT * FROM source