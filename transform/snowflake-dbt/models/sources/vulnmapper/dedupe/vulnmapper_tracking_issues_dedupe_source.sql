{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'tracking_issues'),
    partition_by='uuid, issue_id, issue_title, issue_url, issue_owner, provider_internal_id, provider_tracking_state, project_id, provider_id',
    order_by='loaded_at desc'
) }}