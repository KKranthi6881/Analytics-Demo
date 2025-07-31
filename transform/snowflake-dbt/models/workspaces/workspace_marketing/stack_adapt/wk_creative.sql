{{ config(
    alias='wk_creative',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('creative_source') }}
)

SELECT * FROM source