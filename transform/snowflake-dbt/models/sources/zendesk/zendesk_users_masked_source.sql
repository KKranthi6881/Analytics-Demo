WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'user') }}

),

renamed AS (

    SELECT  
        id                                              AS user_id,
        organization_id                                 AS organization_id,
        name                                            AS name, 
        email                                           AS email,
        phone                                           AS phone,
        restricted_agent                                AS is_restricted_agent,
        role                                            AS role,
        suspended                                       AS is_suspended,

        --time
        time_zone,
        created_at,
        updated_at

    FROM source

)

SELECT *
FROM renamed
