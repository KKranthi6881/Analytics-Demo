{{ config(alias='wk_vulnmapper_vulnerabilities') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_vulnerabilities_source') }}
)

SELECT * FROM source