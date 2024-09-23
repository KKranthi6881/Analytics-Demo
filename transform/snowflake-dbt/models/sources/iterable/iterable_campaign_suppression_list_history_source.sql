WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','campaign_suppression_list_history') }}
 
), final AS (
 
    SELECT
        id::VARCHAR                      AS campaign_list_id,
        suppressed_list_id::VARCHAR      AS campaign_suppressed_list_id,
        updated_at::TIMESTAMP            AS campaign_list_updated_at
    FROM source

)

SELECT *
FROM final
