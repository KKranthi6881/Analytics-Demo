{{ config(
    alias='wk_insight_campaign_group_retargeting_segment',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_retargeting_segment_source') }}
)

SELECT * FROM source