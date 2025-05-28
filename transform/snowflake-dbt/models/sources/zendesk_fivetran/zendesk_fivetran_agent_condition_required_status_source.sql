WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'agent_condition_required_status') }}

),

renamed AS (

    SELECT

        --ids
        _fivetran_id                                        AS agent_condition_required_status_id,
        agent_condition_id                                  AS agent_condition_id,

        --fields
        status                                              AS required_status,

        --metadata
        _fivetran_deleted                                   AS is_deleted,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed