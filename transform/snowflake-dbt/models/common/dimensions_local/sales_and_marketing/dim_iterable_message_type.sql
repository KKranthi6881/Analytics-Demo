SELECT
-- Ids
    iterable_unique_message_type_sk,
    iterable_message_type_id,
    iterable_user_fivetran_id,
    iterable_message_channel_id,

-- Dates
    iterable_message_created_at,
    iterable_message_created_date,
    iterable_message_updated_at_last,

-- Dimensions
    iterable_message_name,
    iterable_message_rate_limit_per_minute,
    iterable_message_subscription_policy
FROM {{ ref('prep_iterable_message_type')}}