{{ config(
    alias='wk_cornerstone_training_assignment_user',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_training_assignment_user_source') }}
)

SELECT * FROM source