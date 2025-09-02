{{ config(alias='wk_vulnmapper_container_images') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_container_images_source') }}
)

SELECT * FROM source