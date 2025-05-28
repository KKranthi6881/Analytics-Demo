WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_field_option') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS ticket_field_option_id,
        ticket_custom_field_id                              AS ticket_custom_field_id,

        --fields
        value                                               AS option_value,
        name                                                AS option_name,
        "DEFAULT"                                           AS is_default_option,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed