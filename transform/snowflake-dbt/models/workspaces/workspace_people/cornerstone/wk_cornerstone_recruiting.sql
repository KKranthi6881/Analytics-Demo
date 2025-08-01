{{ config(
    alias='wk_cornerstone_recruiting',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_recruiting_source') }}
)

SELECT * FROM source