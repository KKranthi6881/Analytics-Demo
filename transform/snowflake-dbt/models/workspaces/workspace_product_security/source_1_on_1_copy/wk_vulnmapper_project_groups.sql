{{ config(alias='wk_vulnmapper_project_groups') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_project_groups_source') }}
)

SELECT * FROM source