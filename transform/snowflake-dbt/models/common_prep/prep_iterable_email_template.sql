{{ simple_cte([
    ('iterable_email_template_history_source', 'iterable_email_template_history_source'),
    ('iterable_template_history_source', 'iterable_template_history_source'),
    ('iterable_email_link_param_history_source', 'iterable_email_link_param_history_source')
]) }}

, final AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['iterable_email_template_history_source.email_template_id','iterable_email_template_history_source.email_template_updated_at']) }} AS iterable_unique_email_template_id,
        iterable_email_template_history_source.email_template_id AS iterable_email_template_id,
        iterable_email_template_history_source.email_template_updated_at AS iterable_email_template_updated_at,
        iterable_email_template_history_source.email_template_campaign_id AS iterable_email_template_campaign_id,
        iterable_email_template_history_source.email_template_from_email AS iterable_email_template_from_email,
        iterable_email_template_history_source.email_template_from_name AS iterable_email_template_from_name,
        iterable_email_template_history_source.email_template_google_analytics_campaign_name AS iterable_email_template_google_analytics_campaign_name,
        iterable_email_template_history_source.email_template_html AS iterable_email_template_html,
        iterable_email_template_history_source.email_template_plain_text AS iterable_email_template_plain_text,
        iterable_email_template_history_source.email_template_preheader_text AS iterable_email_template_preheader_text,
        iterable_email_template_history_source.email_template_reply_to_email AS iterable_email_template_reply_to_email,
        iterable_email_template_history_source.email_template_subject AS iterable_email_template_subject,
        iterable_email_template_history_source.email_template_locale AS iterable_email_template_locale,
        iterable_email_template_history_source.email_template_cache_data_feed AS iterable_email_template_cache_data_feed,
        iterable_email_template_history_source.email_template_data_feed_id AS iterable_email_template_data_feed_id,
        iterable_email_template_history_source.email_template_data_feed_ids AS iterable_email_template_data_feed_ids,
        iterable_email_template_history_source.is_email_template_default_locale AS iterable_email_template_is_default_locale,
        iterable_email_template_history_source.email_template_merge_data_feed_context AS iterable_email_template_merge_data_feed_context,
        iterable_template_history_source.template_message_type_id AS message_template_type_id,
        iterable_template_history_source.client_template_id AS message_template_client_id,
        iterable_template_history_source.template_created_at AS message_template_created_at,
        iterable_template_history_source.template_creator_user_id AS message_template_creator_user_id,
        iterable_template_history_source.template_name AS message_template_name,
        iterable_template_history_source.template_type AS message_template_type,
        iterable_email_link_param_history_source.email_link_param_key AS iterable_email_link_key, 
        iterable_email_link_param_history_source.email_link_param_updated_at AS iterable_email_link_updated_at,
        iterable_email_link_param_history_source.email_link_param_value AS iterable_email_link_value,
        MAX(iterable_template_history_source.template_updated_at) AS message_template_updated_at_last
    FROM iterable_email_template_history_source
    LEFT JOIN iterable_template_history_source
        ON iterable_email_template_history_source.email_template_id=iterable_template_history_source.template_id
            AND iterable_email_template_history_source.email_template_updated_at=iterable_template_history_source.template_updated_at
    LEFT JOIN iterable_email_link_param_history_source
        ON iterable_email_template_history_source.email_template_id=iterable_email_link_param_history_source.email_template_id
    {{dbt_utils.group_by(n=27)}}

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-24"
) }}