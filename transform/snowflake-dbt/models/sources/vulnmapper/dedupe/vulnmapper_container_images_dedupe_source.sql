{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'container_images'),
    partition_by='uuid, image_specification, image_url, image_owner, provider_id, operating_system_id, created_at, updated_at',
    order_by='loaded_at desc'
) }}