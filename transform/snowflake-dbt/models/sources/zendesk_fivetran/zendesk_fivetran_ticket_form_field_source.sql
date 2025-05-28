WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_form_field') }}

),

renamed AS (

    SELECT

        --ids
        ticket_form_id                                      AS ticket_form_id,
        ticket_field_id                                     AS ticket_field_id,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed