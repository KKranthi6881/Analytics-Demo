{{ config(
    alias='wk_reddit_ads_geolocation',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_geolocation_source') }}
)

SELECT * FROM source