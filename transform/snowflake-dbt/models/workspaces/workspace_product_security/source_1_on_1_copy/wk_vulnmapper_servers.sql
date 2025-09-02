{{ config(alias='wk_vulnmapper_servers') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_servers_source') }}
)

SELECT * FROM source