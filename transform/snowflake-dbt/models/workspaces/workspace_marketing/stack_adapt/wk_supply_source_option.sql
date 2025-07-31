{{ config(
    alias='wk_supply_source_option',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('supply_source_option_source') }}
)

SELECT * FROM source