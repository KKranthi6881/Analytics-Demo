WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','email_link_param_history') }}
 
), final AS (
 
    SELECT
        key::VARCHAR            AS email_link_param_key,
        value::VARCHAR          AS email_link_param_value,
        template_id::VARCHAR    AS email_template_id,
        updated_at::TIMESTAMP   AS email_link_param_updated_at
    FROM source

)

SELECT *
FROM final
