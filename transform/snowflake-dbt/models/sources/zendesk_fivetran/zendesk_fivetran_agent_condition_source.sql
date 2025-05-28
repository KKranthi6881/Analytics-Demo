WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'agent_condition') }}

),

renamed AS (

    SELECT

        --ids
        _fivetran_id                                        AS agent_condition_id,
        ticket_form_id                                      AS ticket_form_id,
        parent_field_id                                     AS parent_field_id,
        child_field_id                                      AS child_field_id,

        --fields
        value                                               AS condition_value,
        is_required                                         AS is_required,
        parent_field_type                                   AS parent_field_type,
        required_on_statuses_type                           AS required_on_statuses_type,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed