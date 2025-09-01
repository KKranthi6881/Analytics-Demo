{{ config(alias='wk_vulnmapper_tracking_issues_vulnerabilities_mapping') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_tracking_issues_vulnerabilities_mapping_source') }}
)

SELECT * FROM source