WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','campaign_list_history') }}
 
), final AS (
 
    SELECT
        campaign_id::VARCHAR           AS campaign_id,
        list_id::VARCHAR               AS campaign_list_id,
        updated_at::TIMESTAMP          AS campaign_list_updated_at
    FROM source

)

SELECT *
FROM final
