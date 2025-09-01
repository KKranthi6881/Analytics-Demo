{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe', 'mapping']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'tracking_issues_vulnerabilities_mapping'),
    partition_by='tracking_issue_uuid, vulnerability_uuid',
    order_by='loaded_at desc'
) }}