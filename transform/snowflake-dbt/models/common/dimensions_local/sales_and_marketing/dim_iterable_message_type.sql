SELECT
-- Ids
    iterable_message_type_sk,

-- Message Type Info
    iterable_message_name,
    iterable_message_rate_limit_per_minute,
    iterable_message_subscription_policy
FROM {{ ref('prep_iterable_message_type')}}