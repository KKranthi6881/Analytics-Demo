WITH source AS (

    SELECT *
    FROM {{ source('zendesk_fivetran', 'user') }}

),

renamed AS (

    SELECT

        --ids
        id                                                  AS user_id,
        custom_role_id                                      AS custom_role_id,
        default_group_id                                    AS default_group_id,
        organization_id                                     AS organization_id,

        -- fields
        IFF(lower(email) LIKE '%gitlab.com',
          name,
          md5(name))                                        AS user_name, -- mask names of users unless part of GitLab
        role                                                AS user_role,
        IFF(lower(email) LIKE '%gitlab.com', 
          email, 
          md5(email))                                       AS email, -- mask emails of users unless part of GitLab 
        phone,
        -- dates
        created_at,
        _fivetran_synced                                    AS synced_at

    FROM source

)

SELECT *
FROM renamed