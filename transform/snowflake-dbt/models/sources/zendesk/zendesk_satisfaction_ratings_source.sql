WITH source AS (

    SELECT *
    FROM {{ ref('zendesk_fivetran_satisfaction_rating_source') }}

),

renamed AS (

    SELECT

        --ids
        satisfaction_rating_id                              AS satisfaction_rating_id,
        assignee_id                                         AS assignee_id,
        group_id                                            AS group_id,

        requester_id                                        AS requester_id,
        ticket_id                                           AS ticket_id,

        --field
        rating_comment                                      AS comment,
        rating_reason                                       AS reason,
        satisfaction_score                                  AS score,
        rating_url                                          AS satisfaction_rating_url,


        --dates
        created_at,
        updated_at

    FROM source

)

SELECT *
FROM renamed
