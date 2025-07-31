{{ config(
    alias='wk_cornerstone_performance_review',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_performance_review_source') }}
)

SELECT * FROM source