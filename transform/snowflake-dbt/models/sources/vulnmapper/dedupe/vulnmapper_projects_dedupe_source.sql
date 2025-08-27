{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'projects'),
    partition_by='uuid, project_path, provider_project_id, provider_id, parent_group_id, is_public, created_at, updated_at',
    order_by='loaded_at desc'
) }}