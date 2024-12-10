SELECT
-- Ids
    prep_iterable_message_channel.iterable_channel_sk,
    prep_iterable_message_type.iterable_message_type_sk,
    prep_iterable_message_type.iterable_message_type_id,
    prep_iterable_message_type.iterable_user_fivetran_id,
    prep_iterable_message_type.iterable_message_channel_id,
    prep_iterable_message_type.iterable_message_created_date_id,
    {{ get_date_id('prep_iterable_message_type.iterable_message_updated_at_last') }} AS iterable_message_updated_at_id,
    

-- Dates
    prep_iterable_message_type.iterable_message_created_at,
    prep_iterable_message_type.iterable_message_created_date,
    prep_iterable_message_type.iterable_message_updated_at_last

FROM {{ ref('prep_iterable_message_type')}}
LEFT JOIN {{ ref('prep_iterable_message_channel')}}
    ON prep_iterable_message_type.iterable_message_channel_id=prep_iterable_message_channel.iterable_channel_id