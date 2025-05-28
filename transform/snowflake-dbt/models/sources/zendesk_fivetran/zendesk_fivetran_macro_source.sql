WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'macro') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS macro_id,

        --fields
        active                                              AS is_active,
        app_installation                                    AS app_installation,
        description                                         AS macro_description,
        position                                            AS macro_position,
        restriction                                         AS restriction,
        title                                               AS macro_title,
        url                                                 AS macro_url,
        "DEFAULT"                                           AS is_default_macro,
        permissions                                         AS permissions,

        --dates
        created_at,
        updated_at,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed