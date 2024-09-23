WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','campaign_history') }}
 
), final AS (
 
    SELECT
        id::VARCHAR                      AS campaign_id,
        updated_at::TIMESTAMP            AS campaign_updated_at,
        template_id::VARCHAR             AS campaign_template_id,
        name::VARCHAR                    AS campaign_name,
        recurring_campaign_id::VARCHAR   AS recurring_campaign_id,
        created_at::TIMESTAMP            AS campaign_created_at,
        created_by_user_id::VARCHAR      AS campaign_created_by_user_id,
        ended_at::TIMESTAMP              AS campaign_ended_at,
        campaign_state::VARCHAR          AS campaign_state,
        type::VARCHAR                    AS campaign_type,
        message_medium::VARCHAR          AS campaign_message_medium,
        workflow_id::VARCHAR             AS campaign_workflow_id
    FROM source

)

SELECT *
FROM final
