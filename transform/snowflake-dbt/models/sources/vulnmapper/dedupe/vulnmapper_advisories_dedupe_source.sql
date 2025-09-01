{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'advisories'),
    partition_by='uuid',
    order_by='coalesce(updated_at, created_at, loaded_at) desc, loaded_at desc'
) }}