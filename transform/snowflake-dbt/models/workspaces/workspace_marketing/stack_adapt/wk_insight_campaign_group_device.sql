{{ config(
    alias='wk_insight_campaign_group_device',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_device_source') }}
)

SELECT * FROM source