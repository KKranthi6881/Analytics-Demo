{{ config(alias='wk_vulnmapper_tracking_issues') }}

WITH source AS (
  SELECT *
  FROM {{ ref('vulnmapper_tracking_issues_source') }}
)

SELECT * FROM source