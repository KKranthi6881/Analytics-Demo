WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','list_user_history') }}
 
), final AS (

    SELECT
        list_id::VARCHAR          AS list_id,
        updated_at::TIMESTAMP     AS list_user_history_updated_at,
        _fivetran_id::VARCHAR     AS user_fivetran_id
    FROM source

)

SELECT *
FROM final