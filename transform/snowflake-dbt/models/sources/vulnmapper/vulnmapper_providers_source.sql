WITH source AS (

    SELECT *
    FROM {{ ref('vulnmapper_providers_dedupe_source') }}

),

renamed AS (

    SELECT

        --ids
        uuid                                                AS provider_id,

        --fields
        name                                                AS provider_name,
        description                                         AS provider_description,

        --dates
        loaded_at

    FROM source

)

SELECT *
FROM renamed