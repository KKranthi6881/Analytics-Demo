{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'servers'),
    partition_by='uuid, server_name, server_status, provider_server_id, provider_id, operating_system_id, created_at, updated_at',
    order_by='loaded_at desc'
) }}