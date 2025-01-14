{{ simple_cte([
    ('iterable_event_source', 'iterable_event_source') 
]) }},

final AS (

  SELECT DISTINCT
  -- Ids
    iterable_event_fivetran_id,

    -- Event Info
    iterable_event_name,
    iterable_event_ip,
    is_iterable_custom_event,
    iterable_event_recipient_state,
    iterable_event_status,
    iterable_event_unsubscribe_source,
    iterable_event_user_agent,
    iterable_event_transactional_data,
    iterable_event_additional_properties
  FROM iterable_event_source

)

SELECT *
FROM final
