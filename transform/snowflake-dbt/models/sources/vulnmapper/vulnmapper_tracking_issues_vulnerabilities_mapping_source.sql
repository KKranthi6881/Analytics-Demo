WITH source AS (

    SELECT *
    FROM {{ ref('vulnmapper_tracking_issues_vulnerabilities_mapping_dedupe_source') }}

),

renamed AS (

    SELECT

        --ids
        vulnerability_uuid                                  AS vulnerability_id,
        tracking_issue_uuid                                AS tracking_issue_id,

        --dates
        loaded_at

    FROM source

)

SELECT *
FROM renamed