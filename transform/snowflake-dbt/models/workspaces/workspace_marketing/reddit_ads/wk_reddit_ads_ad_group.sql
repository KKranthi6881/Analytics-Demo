{{ config(
    alias='wk_reddit_ads_ad_group',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_ad_group_source') }}
)

SELECT * FROM source