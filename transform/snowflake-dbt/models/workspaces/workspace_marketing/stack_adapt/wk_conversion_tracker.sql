{{ config(
    alias='wk_conversion_tracker',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('conversion_tracker_source') }}
)

SELECT * FROM source