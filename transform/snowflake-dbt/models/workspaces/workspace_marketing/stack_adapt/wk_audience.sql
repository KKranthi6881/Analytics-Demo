{{ config(
    alias='wk_audience',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('audience_source') }}
)

SELECT * FROM source