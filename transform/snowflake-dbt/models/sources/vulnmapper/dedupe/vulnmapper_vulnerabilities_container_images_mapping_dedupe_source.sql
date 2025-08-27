{{ config(
    materialized='table',
    tags=['vulnmapper', 'dedupe', 'mapping']
) }}

{{ dbt_utils.deduplicate(
    relation=source('vulnmapper', 'vulnerabilities_container_images_mapping'),
    partition_by='vulnerability_uuid, container_image_uuid',
    order_by='loaded_at desc'
) }}