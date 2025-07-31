{{ config(
    alias='wk_reddit_ads_campaign',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_campaign_source') }}
)

SELECT * FROM source