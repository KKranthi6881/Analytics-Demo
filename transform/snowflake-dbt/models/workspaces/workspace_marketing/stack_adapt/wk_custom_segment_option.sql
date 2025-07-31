{{ config(
    alias='wk_custom_segment_option',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('custom_segment_option_source') }}
)

SELECT * FROM source