{{ config(alias='wk_vulnmapper_providers') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_providers_source') }}
)

SELECT * FROM source