{{ config(alias='wk_vulnmapper_packages') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_packages_source') }}
)

SELECT * FROM source