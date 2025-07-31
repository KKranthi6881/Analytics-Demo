{{ config(
    alias='wk_retargeting_audience',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('retargeting_audience_source') }}
)

SELECT * FROM source