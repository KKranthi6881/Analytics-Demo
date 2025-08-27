{{ config(
    materialized='table',
    tags=['vulnmapper', 'staging', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'providers'),
    partition_by='uuid, name, description',
    order_by='loaded_at desc'
) }}