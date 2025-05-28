WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_field_history') }}

),

renamed AS (

    SELECT

        --ids
        ticket_id                                           AS ticket_id,
        user_id                                             AS user_id,

        --fields
        field_name                                          AS field_name,
        value                                               AS field_value,

        --via fields
        via_channel                                         AS via_channel,
        via_source_from_id                                  AS via_source_from_id,
        via_source_from_title                               AS via_source_from_title,
        via_source_from_address                             AS via_source_from_address,
        via_source_from_name                                AS via_source_from_name,
        via_source_from_subject                             AS via_source_from_subject,
        via_source_from_channel                             AS via_source_from_channel,
        via_source_from_post_url                            AS via_source_from_post_url,
        via_source_from_original_recipients                 AS via_source_from_original_recipients,
        via_source_from_revision_id                         AS via_source_from_revision_id,
        via_source_from_deleted                             AS via_source_from_deleted,
        via_source_to_name                                  AS via_source_to_name,
        via_source_to_address                               AS via_source_to_address,
        via_source_rel                                      AS via_source_rel,

        --dates
        updated                                             AS updated_at,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed