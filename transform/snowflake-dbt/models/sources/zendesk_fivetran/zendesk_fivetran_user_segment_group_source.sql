WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'user_segment_group') }}

),

renamed AS (

    SELECT

        --ids
        user_segment_id                                     AS user_segment_id,
        group_id                                            AS group_id,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed