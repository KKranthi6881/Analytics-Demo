/*

  PURPOSE:
  This model extracts the creator_id for namespaces from the audit_events table.
  It is designed to run ONLY ONCE and never update after the initial build.
  
  BACKGROUND:
  Historically, the creator_id for namespaces was only available in the audit_events table. 
  Engineering has added the column to the namespaces table going forward, but historical data 
  still requires this lookup.
  
  IMPLEMENTATION DETAILS:
  - This model is configured as incremental with full_refresh=false to prevent 
    it from being rebuilt, even with a --full-refresh flag.
  - On the initial run, it extracts all historical creator_id data from audit_events.
  - On all subsequent runs, it returns an empty result set (WHERE 1=0).
*/


{{
  config(
    materialized='incremental',
    unique_key='namespace_id',
    incremental_strategy='merge',
    on_schema_change='ignore',
    full_refresh = false
  )
}}

WITH historical_namespace_creators AS (

SELECT
    audit_events.author_id AS creator_id,
    audit_events.entity_id AS namespace_id
  FROM {{ref('gitlab_dotcom_audit_events_source')}} AS audit_events
  INNER JOIN {{ref('gitlab_dotcom_audit_event_details')}} AS audit_event_details
    ON audit_events.audit_event_id = audit_event_details.audit_event_id
  WHERE audit_events.entity_type = 'Group'
    AND (
      (audit_event_details.key_name = 'add' AND audit_event_details.key_value = 'group')
      OR
      (audit_event_details.key_name = 'custom_message' AND audit_event_details.key_value = 'Added group')
    )
  GROUP BY 1, 2
)

{% if is_incremental() %}
  -- Return empty set for incremental runs
  SELECT * FROM historical_namespace_creators WHERE 1=0
{% else %}
  -- Initial run - include all historical data
  SELECT * FROM historical_namespace_creators
{% endif %}