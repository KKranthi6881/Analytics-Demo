{{ config(
    alias='wk_reddit_ads_targeting_custom_audience',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_targeting_custom_audience_source') }}
)

SELECT * FROM source