{{ simple_cte([
    ('iterable_message_source', 'iterable_message_source'),
    ('iterable_user_unsubscribed_message_type_source', 'iterable_user_unsubscribed_message_type_source')
]) }}

, final AS (

    SELECT
        iterable_message_source.message_id                                                     AS iterable_message_id,
        iterable_user_unsubscribed_message_type_source.unsubscribed_message_user_fivetran_id   AS iterable_user_fivetran_id,
        iterable_message_source.message_name                                                   AS iterable_message_name,
        iterable_message_source.message_channel_id                                             AS iterable_message_channel_id,
        iterable_message_source.message_created_at                                             AS iterable_message_created_at,
        iterable_message_source.message_rate_limit_per_minute                                  AS iterable_message_rate_limit_per_minute,
        iterable_message_source.message_subscription_policy                                    AS iterable_message_subscription_policy,
        MAX(iterable_message_source.message_updated_at)                                        AS iterable_message_updated_at_last
    FROM iterable_message_source
    LEFT JOIN iterable_user_unsubscribed_message_type_source
        ON iterable_message_source.message_id=iterable_user_unsubscribed_message_type_source.unsubscribed_message_type_id
    {{dbt_utils.group_by(n=7)}}

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-23"
) }}