{{ config(
    alias='wk_stats_delivery_native_ad',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_native_ad_source') }}
)

SELECT * FROM source