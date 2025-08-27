{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'project_groups'),
    partition_by='uuid, group_path, provider_project_id, provider_id, parent_group_id, is_public, created_at, updated_at',
    order_by='loaded_at desc'
) }}