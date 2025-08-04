{{ config(
    alias='wk_cornerstone_training_curricula',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_training_curricula_source') }}
)

SELECT * FROM source