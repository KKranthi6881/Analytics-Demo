WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'user_segment') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS user_segment_id,

        --fields
        built_in                                            AS is_built_in,
        name                                                AS segment_name,
        user_type                                           AS user_type,

        --dates
        created_at,
        updated_at,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed