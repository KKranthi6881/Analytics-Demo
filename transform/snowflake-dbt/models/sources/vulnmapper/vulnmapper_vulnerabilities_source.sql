WITH source AS (

    SELECT *
    FROM {{ source('vulnmapper', 'vulnerabilities') }}

),

renamed AS (

    SELECT

        --ids
        uuid                                                AS vulnerability_id,
        projectuuid                                         AS project_id,
        advisoryuuid                                        AS advisory_id,
        osuuid                                              AS operating_system_id,
        provideruuid                                        AS provider_id,

        --fields
        url                                                 AS vulnerability_url,
        description                                         AS vulnerability_description,
        location                                            AS vulnerability_location,
        scannertype                                         AS scanner_type,
        findingtype                                         AS finding_type,
        providertrackingid                                  AS provider_tracking_id,
        providertrackingdescription                         AS provider_tracking_description,
        providertrackingstate                               AS provider_tracking_state,
        providertrackingseverity                            AS provider_tracking_severity,
        owner                                               AS vulnerability_owner,

        --dates
        createdat                                           AS created_at,
        updatedat                                           AS updated_at,
        loaded_at                                           AS loaded_at

    FROM source

)

SELECT *
FROM renamed