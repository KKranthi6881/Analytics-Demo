{{ config(
    alias='wk_reddit_ads_business_account',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('reddit_ads_business_account_source') }}
)

SELECT * FROM source