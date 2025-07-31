{{ config(
    alias='wk_reddit_ads_interest',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_interest_source') }}
)

SELECT * FROM source