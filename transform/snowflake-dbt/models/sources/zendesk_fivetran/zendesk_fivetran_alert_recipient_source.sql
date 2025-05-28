WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'alert_recipient') }}

),

renamed AS (

    SELECT

        --ids
        ticket_alert_id                                     AS ticket_alert_id,
        user_id                                             AS user_id,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed