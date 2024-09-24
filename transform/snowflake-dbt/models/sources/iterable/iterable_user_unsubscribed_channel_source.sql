WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','user_unsubscribed_channel') }}
 
), final AS (
 
    SELECT   
      channel_id::NUMBER     AS channel_id,
      _fivetran_id::VARCHAR  AS user_unsubscribe_fivetran_id
    FROM source
)

SELECT *
FROM final
