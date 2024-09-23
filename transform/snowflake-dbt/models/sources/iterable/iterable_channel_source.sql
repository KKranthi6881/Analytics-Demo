WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','channel') }}
 
), final AS (
 
    SELECT
        id::VARCHAR                AS channel_id,
        channel_type::VARCHAR      AS channel_type,
        message_medium::VARCHAR    AS channel_message_medium,
        name::VARCHAR              AS channel_name
    FROM source

)

SELECT *
FROM final
