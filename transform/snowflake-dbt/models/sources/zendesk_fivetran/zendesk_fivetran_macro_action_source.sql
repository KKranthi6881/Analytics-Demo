WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'macro_action') }}

),

renamed AS (

    SELECT

        --ids
        macro_id                                            AS macro_id,

        --fields
        field                                               AS action_field,

        --metadata
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed