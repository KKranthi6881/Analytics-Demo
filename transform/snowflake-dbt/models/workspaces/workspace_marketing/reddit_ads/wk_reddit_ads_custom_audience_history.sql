{{ config(
    alias='wk_reddit_ads_custom_audience_history',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_custom_audience_history_source') }}
)

SELECT * FROM source