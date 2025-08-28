WITH source AS (

    SELECT *
    FROM {{ ref('vulnmapper_vulnerabilities_servers_mapping_dedupe_source') }}

),

renamed AS (

    SELECT

        --ids
        server_uuid                                         AS server_id,
        vulnerability_uuid                                  AS vulnerability_id,

        --dates
        loaded_at

    FROM source

)

SELECT *
FROM renamed