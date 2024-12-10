SELECT
-- Ids
    iterable_event_sk,
    iterable_event_fivetran_id,
    iterable_user_fivetran_id,
    iterable_event_campaign_id,
    iterable_event_message_id,
    iterable_event_content_id,
    iterable_event_message_bus_id,
    iterable_event_message_type_id,
    iterable_event_created_at_id,

-- Date
    iterable_event_created_at
FROM {{ ref('prep_iterable_event')}}