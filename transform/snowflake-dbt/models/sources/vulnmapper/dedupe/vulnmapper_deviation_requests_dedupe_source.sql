{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'deviation_requests'),
    partition_by='uuid, request_identifier, request_title, request_description, request_type, internal_id, package_name, provider_id, created_at, updated_at',
    order_by='loaded_at desc'
) }}