{{ config(
    alias='wk_creative_data',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('creative_data_source') }}
)

SELECT * FROM source