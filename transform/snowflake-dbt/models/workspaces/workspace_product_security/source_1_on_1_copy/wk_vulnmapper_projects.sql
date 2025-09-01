{{ config(alias='wk_vulnmapper_projects') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_projects_source') }}
)

SELECT * FROM source