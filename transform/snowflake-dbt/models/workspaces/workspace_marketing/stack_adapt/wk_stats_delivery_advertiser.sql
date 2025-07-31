{{ config(
    alias='wk_stats_delivery_advertiser',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('stats_delivery_advertiser_source') }}
)

SELECT * FROM source