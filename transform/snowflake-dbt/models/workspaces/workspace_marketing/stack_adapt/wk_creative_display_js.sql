{{ config(
    alias='wk_creative_display_js',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('creative_display_js_source') }}
)

SELECT * FROM source