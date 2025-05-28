WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'user_segment_tag') }}

),

renamed AS (

    SELECT

        --ids
        user_segment_id                                     AS user_segment_id,

        --fields
        is_or_tag                                           AS is_or_tag,
        tag                                                 AS tag_name,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed