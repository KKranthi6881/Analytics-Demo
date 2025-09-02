{{ config(alias='wk_vulnmapper_vulnerabilities_packages_mapping') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_vulnerabilities_packages_mapping_source') }}
)

SELECT * FROM source