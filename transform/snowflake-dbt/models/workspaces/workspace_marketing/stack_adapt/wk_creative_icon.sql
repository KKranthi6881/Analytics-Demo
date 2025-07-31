{{ config(
    alias='wk_creative_icon',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('creative_icon_source') }}
)

SELECT * FROM source