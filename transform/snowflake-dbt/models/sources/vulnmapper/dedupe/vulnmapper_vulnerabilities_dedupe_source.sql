{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'vulnerabilities'),
    partition_by='uuid, vulnerability_location, vulnerability_url, vulnerability_description, provider_tracking_state, provider_id, operating_system_id, provider_tracking_id, finding_type, provider_tracking_severity, project_id, scanner_type, updated_at, created_at, first_detected_at, last_detected_at, resolved_at',
    order_by='loaded_at desc'
) }}