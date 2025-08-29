WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'ticket_custom_field') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS ticket_custom_field_id,

        --field properties  
        title                                               AS field_title,

        --flags
        active                                              AS is_active,
        
        --dates
        _fivetran_synced

    FROM source

)

SELECT *
FROM renamed