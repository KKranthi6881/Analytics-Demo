WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'group') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS group_id,

        --fields
        name                                                AS group_name,
        url                                                 AS group_url,

        --dates
        created_at,
        updated_at,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed