{{
  config(
    materialized='view',
    tags=["mnpi_exception"],
    alias='mart_product_usage_health_score'
  )
}}
SELECT *
FROM {{ ref('mart_product_usage_health_score') }}
