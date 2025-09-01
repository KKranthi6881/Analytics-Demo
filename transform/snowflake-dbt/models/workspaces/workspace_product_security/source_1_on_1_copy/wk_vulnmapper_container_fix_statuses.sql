{{ config(alias='wk_vulnmapper_container_fix_statuses') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_container_fix_statuses_source') }}
)

SELECT * FROM source