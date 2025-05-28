WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_collaborator') }}

),

renamed AS (

    SELECT

        --ids
        ticket_id                                           AS ticket_id,
        user_id                                             AS user_id,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed