{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe', 'mapping']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'vulnerabilities_advisories_mapping'),
    partition_by='vulnerability_uuid, advisory_uuid',
    order_by='loaded_at desc'
) }}