{{ simple_cte([
    ('iterable_event_source', 'iterable_event_source') 
]) }}

, final AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['event_fivetran_id','user_fivtran_id']) }} 
                                    AS iterable_event_unique_id,
        event_fivetran_id           AS iterable_event_fivetran_id,
        user_fivtran_id             AS iterable_user_fivtran_id,
        event_campaign_id           AS iterable_event_campaign_id,
        event_message_id            AS iterable_event_message_id,
        event_content_id            AS iterable_event_content_id,
        event_created_at            AS iterable_event_created_at,
        event_name                  AS iterable_event_name,
        event_ip                    AS iterable_event_ip,
        is_custom_event             AS is_iterable_custom_event,
        event_message_bus_id        AS iterable_event_message_bus_id,
        event_message_type_id       AS iterable_event_message_type_id,
        event_recipient_state       AS iterable_event_recipient_state,
        event_status                AS iterable_event_status,
        event_unsubscribe_source    AS iterable_event_unsubscribe_source,
        event_user_agent            AS iterable_event_user_agent,
        event_user_agent_device     AS iterable_event_user_agent_device,
        event_transactional_data    AS iterable_event_transactional_data,
        event_additional_properties AS iterable_event_additional_properties
    FROM iterable_event_source

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-24"
) }}