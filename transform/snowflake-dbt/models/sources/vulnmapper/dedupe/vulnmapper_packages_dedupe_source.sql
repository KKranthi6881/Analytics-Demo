{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'packages'),
    partition_by='uuid, package_architecture, package_name, package_version, source_package_name, source_package_version, provider_id, operating_system_id, updated_at, created_at',
    order_by='loaded_at desc'
) }}