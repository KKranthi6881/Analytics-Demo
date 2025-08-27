{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'operating_systems'),
    partition_by='uuid, os_type, os_release, os_codename, created_at, updated_at',
    order_by='loaded_at desc'
) }}