SELECT
    iterable_channel_sk,
    iterable_channel_type,
    iterable_channel_message_medium,
    iterable_channel_name
FROM {{ ref('prep_iterable_message_channel')}}