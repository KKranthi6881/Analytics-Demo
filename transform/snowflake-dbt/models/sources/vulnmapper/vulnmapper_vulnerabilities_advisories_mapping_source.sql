WITH source AS (

    SELECT *
    FROM {{ ref('vulnmapper_vulnerabilities_advisories_mapping_dedupe_source') }}

),

renamed AS (

    SELECT

        --ids
        advisory_uuid                                         AS advisory_id,
        vulnerability_uuid                                  AS vulnerability_id,

        --dates
        loaded_at

    FROM source

)

SELECT *
FROM renamed
