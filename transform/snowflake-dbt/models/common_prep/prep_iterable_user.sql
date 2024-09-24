{{ simple_cte([
    ('iterable_user_history_source', 'iterable_user_history_source'),
    ('iterable_user_unsubscribed_channel_source', 'iterable_user_unsubscribed_channel_source'),
    ('iterable_channel_source', 'iterable_channel_source')
]) }}

, iterable_user_history_source_hash AS (

    SELECT
        {{ hash_sensitive_columns('iterable_user_history_source') }}
    FROM iterable_user_history_source

), 

final AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['iterable_user_history_source_hash.fivetran_id','iterable_user_history_source_hash.updated_at','iterable_user_unsubscribed_channel_source.channel_id']) }} AS iterable_user_unique_id,
        iterable_user_history_source_hash.fivetran_id AS iterable_user_fivetran_id,
        iterable_user_history_source_hash.email_hash AS iterable_user_email_hash,
        iterable_user_history_source_hash.first_name_hash AS iterable_user_first_name_hash,
        iterable_user_history_source_hash.last_name_hash AS iterable_user_last_name_hash,
        iterable_user_history_source_hash.phone_number_hash AS iterable_user_phone_number_hash,
        COALESCE(iterable_user_history_source_hash.user_id,iterable_user_history_source_hash.iterable_user_id) AS iterable_user_id,
        iterable_user_history_source_hash.updated_at AS iterable_user_updated_at,
        iterable_user_history_source_hash.signup_date AS iterable_user_signup_date,
        iterable_user_history_source_hash.signup_source AS iterable_user_signup_source,
        iterable_user_history_source_hash.email_list_ids AS iterable_user_email_list_ids,
        iterable_user_history_source_hash.phone_number_carrier AS iterable_user_phone_number_carrier,
        iterable_user_history_source_hash.phone_number_country_code_iso AS iterable_user_phone_number_country_code_iso,
        iterable_user_history_source_hash.phone_number_line_type AS iterable_user_phone_number_line_type,
        iterable_user_history_source_hash.phone_number_updated_at AS iterable_user_phone_number_updated_at,
        iterable_user_history_source_hash.additional_properties AS iterable_user_additional_properties,
        iterable_user_unsubscribed_channel_source.channel_id AS iterable_user_unsubscribe_channel_id,
        iterable_channel_source.channel_type AS iterable_user_unsubscribed_channel_type,
        iterable_channel_source.channel_message_medium AS iterable_user_unsubscribed_channel_message_medium,
        iterable_channel_source.channel_name AS iterable_user_unsubscribed_channel_name
    FROM iterable_user_history_source_hash
    LEFT JOIN iterable_user_unsubscribed_channel_source
        ON iterable_user_history_source_hash.fivetran_id=iterable_user_unsubscribed_channel_source.user_unsubscribe_fivetran_id
    LEFT JOIN iterable_channel_source
        ON iterable_user_unsubscribed_channel_source.channel_id=iterable_channel_source.channel_id

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-23"
) }}