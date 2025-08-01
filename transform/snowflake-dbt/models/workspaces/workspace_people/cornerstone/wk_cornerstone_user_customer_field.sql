{{ config(
    alias='wk_cornerstone_user_customer_field',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('cornerstone_user_customer_field_source') }}
)

SELECT * FROM source