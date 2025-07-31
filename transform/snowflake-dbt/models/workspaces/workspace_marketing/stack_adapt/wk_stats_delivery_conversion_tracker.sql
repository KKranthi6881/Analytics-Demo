{{ config(
    alias='wk_stats_delivery_conversion_tracker',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_conversion_tracker_source') }}
)

SELECT * FROM source