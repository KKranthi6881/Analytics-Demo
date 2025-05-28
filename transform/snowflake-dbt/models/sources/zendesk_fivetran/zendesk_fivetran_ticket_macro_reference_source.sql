WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_macro_reference') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS ticket_macro_reference_id,
        ticket_id                                           AS ticket_id,
        macro_id                                            AS macro_id,
        user_id                                             AS user_id,

        --fields
        macro_title                                         AS macro_title,
        macro_deleted                                       AS is_macro_deleted,

        --via fields
        via_channel                                         AS via_channel,
        via_source_from_id                                  AS via_source_from_id,
        via_source_from_title                               AS via_source_from_title,
        via_source_from_address                             AS via_source_from_address,
        via_source_to_name                                  AS via_source_to_name,
        via_source_to_address                               AS via_source_to_address,
        via_source_rel                                      AS via_source_rel,

        --dates
        created                                             AS created_at,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed