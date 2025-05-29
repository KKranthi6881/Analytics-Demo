{{ config(alias='wk_gitlab_dotcom_incident_management_timeline_events') }}

WITH source AS (
  SELECT *
  FROM {{ ref('gitlab_dotcom_incident_management_timeline_events_source') }}
)

SELECT * FROM source