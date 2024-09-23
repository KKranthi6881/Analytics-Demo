WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','event') }}
 
), final AS (
 
    SELECT
        _fivetran_id::VARCHAR           AS event_fivetran_id,
        _fivetran_user_id::VARCHAR      AS user_fivtran_id,
        campaign_id::VARCHAR            AS event_campaign_id,
        message_id::VARCHAR             AS event_message_id,
        content_id::VARCHAR             AS event_content_id,
        created_at::TIMESTAMP           AS event_created_at,
        event_name::VARCHAR             AS event_name,
        ip::VARCHAR                     AS event_ip,
        is_custom_event::BOOLEAN        AS is_custom_event,
        message_bus_id::VARCHAR         AS event_message_bus_id,
        message_type_id::VARCHAR        AS event_message_type_id,
        recipient_state::VARCHAR        AS event_recipient_state,
        status::VARCHAR                 AS event_status,
        unsub_source::VARCHAR           AS event_unsubscribe_source,
        user_agent::VARCHAR             AS event_user_agent,
        user_agent_device::VARCHAR      AS event_user_agent_device,
        transactional_data::VARCHAR     AS event_transactional_data,
        additional_properties::ARRAY    AS event_additional_properties
    FROM source

)

SELECT *
FROM final
