{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'container_fix_statuses'),
    partition_by='uuid, container_id, advisory_id, fix_status, operating_system_id, created_at, updated_at',
    order_by='loaded_at desc'
) }}