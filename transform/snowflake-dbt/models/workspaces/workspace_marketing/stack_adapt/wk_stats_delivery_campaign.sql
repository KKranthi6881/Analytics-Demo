{{ config(
    alias='wk_stats_delivery_campaign',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_campaign_source') }}
)

SELECT * FROM source