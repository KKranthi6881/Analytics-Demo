WITH source AS (

    SELECT *
    FROM {{ ref('vulnmapper_vulnerabilities_packages_mapping_dedupe_source') }}

),

renamed AS (

    SELECT

        --ids
        vulnerability_uuid                                  AS vulnerability_id,
        package_uuid                                        AS package_id,

        --dates
        loaded_at

    FROM source

)

SELECT *
FROM renamed