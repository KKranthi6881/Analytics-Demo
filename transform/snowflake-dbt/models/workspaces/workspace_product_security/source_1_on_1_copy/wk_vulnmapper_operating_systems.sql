{{ config(alias='wk_vulnmapper_operating_systems') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_operating_systems_source') }}
)

SELECT * FROM source