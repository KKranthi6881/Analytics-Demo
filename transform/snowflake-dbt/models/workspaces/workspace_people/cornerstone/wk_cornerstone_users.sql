{{ config(
    alias='wk_cornerstone_users',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_users_source') }}
)

SELECT * FROM source