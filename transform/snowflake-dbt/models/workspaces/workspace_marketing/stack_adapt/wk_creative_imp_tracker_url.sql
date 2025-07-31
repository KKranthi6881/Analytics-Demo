{{ config(
    alias='wk_creative_imp_tracker_url',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('creative_imp_tracker_url_source') }}
)

SELECT * FROM source