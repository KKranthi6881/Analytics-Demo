{{ config(alias='wk_vulnmapper_vulnerabilities_container_images_mapping') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_vulnerabilities_container_images_mapping_source') }}
)

SELECT * FROM source