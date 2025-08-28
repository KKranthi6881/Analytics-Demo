{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe', 'mapping']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'vulnerabilities_packages_mapping'),
    partition_by='vulnerability_uuid, package_uuid',
    order_by='loaded_at desc'
) }}