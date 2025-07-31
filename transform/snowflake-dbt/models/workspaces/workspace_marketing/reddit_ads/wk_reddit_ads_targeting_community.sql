{{ config(
    alias='wk_reddit_ads_targeting_community',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_targeting_community_source') }}
)

SELECT * FROM source