{{ config(
    alias='wk_cornerstone_curriculum',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_curriculum_source') }}
)

SELECT * FROM source