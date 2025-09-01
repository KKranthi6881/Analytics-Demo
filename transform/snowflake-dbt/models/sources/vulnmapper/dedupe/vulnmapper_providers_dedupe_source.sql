{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'providers'),
    partition_by='uuid',
    order_by='loaded_at desc'
) }}