{{ config(
    alias='wk_reddit_ads_targeting_geolocation',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_targeting_geolocation_source') }}
)

SELECT * FROM source