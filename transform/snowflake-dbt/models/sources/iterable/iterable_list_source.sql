WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','list') }}
 
), final AS (

    SELECT
        id::VARCHAR              AS list_id,
        created_at::TIMESTAMP    AS list_created_at,
        description::VARCHAR     AS list_description,
        list_type::VARCHAR       AS list_type,
        name::VARCHAR            AS list_name
    FROM source

)

SELECT *
FROM final