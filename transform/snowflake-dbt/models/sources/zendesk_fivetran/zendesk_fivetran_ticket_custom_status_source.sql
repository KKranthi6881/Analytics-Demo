WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_custom_status') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS ticket_custom_status_id,
        ticket_custom_field_id                              AS ticket_custom_field_id,

        --fields
        active                                              AS is_active,
        agent_label                                         AS agent_label,
        description                                         AS status_description,
        end_user_description                                AS end_user_description,
        end_user_label                                      AS end_user_label,
        status_category                                     AS status_category,
        "DEFAULT"                                           AS is_default_status,

        --dates
        created_at,
        updated_at,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed