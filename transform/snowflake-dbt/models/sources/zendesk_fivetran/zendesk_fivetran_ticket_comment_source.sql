WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_comment') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS ticket_comment_id,
        ticket_id                                           AS ticket_id,
        user_id                                             AS user_id,

        --fields
        body                                                AS comment_body,
        html_body                                           AS comment_html_body,
        plain_body                                          AS comment_plain_body,
        public                                              AS is_public,
        metadata                                            AS comment_metadata,
        facebook_comment                                    AS is_facebook_comment,
        voice_comment                                       AS is_voice_comment,
        tweet                                               AS is_tweet,

        --via fields
        via_channel                                         AS via_channel,
        via_source_from_id                                  AS via_source_from_id,
        via_source_from_title                               AS via_source_from_title,
        via_source_from_address                             AS via_source_from_address,
        via_source_from_original_recipients                 AS via_source_from_original_recipients,
        via_source_from_name                                AS via_source_from_name,
        via_source_from_subject                             AS via_source_from_subject,
        via_source_from_channel                             AS via_source_from_channel,
        via_source_from_deleted                             AS via_source_from_deleted,
        via_source_from_username                            AS via_source_from_username,
        via_source_from_facebook_id                         AS via_source_from_facebook_id,
        via_source_from_profile_url                         AS via_source_from_profile_url,
        via_source_from_twitter_id                          AS via_source_from_twitter_id,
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