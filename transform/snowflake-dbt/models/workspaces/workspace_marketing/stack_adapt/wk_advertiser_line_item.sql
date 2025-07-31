{{ config(
    alias='wk_advertiser_line_item',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('advertiser_line_item_source') }}
)

SELECT * FROM source