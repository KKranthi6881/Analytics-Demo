{{ config(
    alias='wk_insight_campaign_audience',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_audience_source') }}
)

SELECT * FROM source