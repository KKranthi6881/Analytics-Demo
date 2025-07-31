{{ config(
    alias='wk_insight_campaign_category',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_category_source') }}
)

SELECT * FROM source