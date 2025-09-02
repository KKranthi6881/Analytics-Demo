{{ config(alias='wk_vulnmapper_advisories') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_advisories_source') }}
)

SELECT * FROM source