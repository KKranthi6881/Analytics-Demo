{{ config(
    alias='wk_cornerstone_training',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_training_source') }}
)

SELECT * FROM source