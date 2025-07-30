{{ config(
    alias='wk_cornerstone_goal',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_goal_source') }}
)

SELECT * FROM source