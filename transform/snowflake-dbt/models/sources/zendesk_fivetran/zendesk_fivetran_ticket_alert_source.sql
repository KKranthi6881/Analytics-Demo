WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_alert') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS ticket_alert_id,
        ticket_id                                           AS ticket_id,
        user_id                                             AS user_id,

        --fields
        type                                                AS alert_type,
        body                                                AS alert_body,
        subject                                             AS alert_subject,
        resource                                            AS alert_resource,

        --via fields
        via_channel                                         AS via_channel,
        via_source_from_id                                  AS via_source_from_id,
        via_source_from_title                               AS via_source_from_title,
        via_source_from_address                             AS via_source_from_address,
        via_source_from_deleted                             AS via_source_from_deleted,
        via_source_from_revision_id                         AS via_source_from_revision_id,
        via_source_from_subject                             AS via_source_from_subject,
        via_source_from_original_recipients                 AS via_source_from_original_recipients,
        via_source_from_name                                AS via_source_from_name,
        via_source_from_channel                             AS via_source_from_channel,
        via_source_from_facebook_id                         AS via_source_from_facebook_id,
        via_source_from_profile_url                         AS via_source_from_profile_url,
        via_source_to_name                                  AS via_source_to_name,
        via_source_to_address                               AS via_source_to_address,
        via_source_to_username                              AS via_source_to_username,
        via_source_to_twitter_id                            AS via_source_to_twitter_id,
        via_source_to_profile_url                           AS via_source_to_profile_url,
        via_source_to_facebook_id                           AS via_source_to_facebook_id,
        via_source_rel                                      AS via_source_rel,

        --dates
        created                                             AS created_at,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed