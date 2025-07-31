{{ config(
    alias='wk_campaign',
    materialized='view'
) }}

WITH source AS (
  SELECT *
  FROM {{ ref('campaign_source') }}
)

SELECT * FROM source