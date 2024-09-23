WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','template_history') }}
 
), final AS (
 
    SELECT
        id::VARCHAR                 AS template_id,
        updated_at::TIMESTAMP       AS template_updated_at,
        message_type_id::VARCHAR    AS template_message_type_id,
        client_template_id::VARCHAR AS client_template_id,
        created_at::TIMESTAMP       AS template_created_at,
        creator_user_id::VARCHAR    AS template_creator_user_id,
        name::VARCHAR               AS template_name,
        template_type::VARCHAR      AS template_type
    FROM source

)

SELECT *
FROM final
