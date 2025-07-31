{{ config(
    alias='wk_reddit_ads_ad',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_ad_source') }}
)

SELECT * FROM source