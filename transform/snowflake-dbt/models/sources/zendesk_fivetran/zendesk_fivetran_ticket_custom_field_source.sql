WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_custom_field') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS ticket_custom_field_id,
        sub_type_id                                         AS sub_type_id,

        --fields
        url                                                 AS field_url,
        key                                                 AS field_key,
        type                                                AS field_type,
        title                                               AS field_title,
        raw_title                                           AS field_raw_title,
        description                                         AS field_description,
        raw_description                                     AS field_raw_description,
        position                                            AS field_position,
        active                                              AS is_active,
        regexp_for_validation                               AS validation_regexp,
        agent_description                                   AS agent_description,
        collapsed_for_agents                                AS is_collapsed_for_agents,
        editable_in_portal                                  AS is_editable_in_portal,
        raw_title_in_portal                                 AS portal_raw_title,
        relationship_target_type                            AS relationship_target_type,
        required                                            AS is_required,
        required_in_portal                                  AS is_required_in_portal,
        removable                                           AS is_removable,
        title_in_portal                                     AS portal_title,
        visible_in_portal                                   AS is_visible_in_portal,
        system                                              AS is_system_field,
        tag                                                 AS field_tag,

        --dates
        created_at,
        updated_at,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed