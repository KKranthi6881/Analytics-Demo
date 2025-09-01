{{ config(alias='wk_vulnmapper_package_fix_statuses') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_package_fix_statuses_source') }}
)

SELECT * FROM source