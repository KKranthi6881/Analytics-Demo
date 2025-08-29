WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_field_option') }}

),

renamed AS (

    SELECT

        --ids
        id                                                 AS ticket_field_option_id,
        ticket_custom_field_id                             AS ticket_custom_field_id,

        --option properties
        name                                                AS option_name,
        value                                               AS option_value,

        --dates
        _fivetran_synced

    FROM source

)

SELECT *
FROM renamed