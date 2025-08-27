{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'advisories'),
    partition_by='uuid, advisory_vector, advisory_score, advisory_url, advisory_impact, advisory_identifier, advisory_description, provider_id, created_at, updated_at',
    order_by='loaded_at desc'
) }}