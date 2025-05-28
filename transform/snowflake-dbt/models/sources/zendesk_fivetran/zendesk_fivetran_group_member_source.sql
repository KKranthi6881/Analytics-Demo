WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'group_member') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS group_member_id,
        user_id                                             AS user_id,
        group_id                                            AS group_id,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed