WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_form_restricted_brand') }}

),

renamed AS (

    SELECT

        --ids
        ticket_form_id                                      AS ticket_form_id,
        brand_id                                            AS brand_id,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed