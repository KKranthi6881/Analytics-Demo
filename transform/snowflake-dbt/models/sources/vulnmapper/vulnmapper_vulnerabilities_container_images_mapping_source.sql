WITH source AS (

    SELECT *
    FROM {{ ref('vulnmapper_vulnerabilities_container_images_mapping_dedupe_source') }}

),

renamed AS (

    SELECT

        --ids
        vulnerability_uuid                                  AS vulnerability_id,
        container_uuid                                      AS container_id,

        --dates
        loaded_at

    FROM source

)

SELECT *
FROM renamed