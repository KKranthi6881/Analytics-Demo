{{ config(
    alias='wk_insight_campaign_group_audience_ab',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_audience_ab_source') }}
)

SELECT * FROM source