{{ config(alias='wk_vulnmapper_deviation_requests') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_deviation_requests_source') }}
)

SELECT * FROM source