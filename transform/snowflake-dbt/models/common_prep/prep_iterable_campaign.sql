{{ simple_cte([
    ('iterable_campaign_history_source', 'iterable_campaign_history_source'),
    ('iterable_campaign_list_history_source', 'iterable_campaign_list_history_source'),
    ('iterable_campaign_suppression_list_history_source', 'iterable_campaign_suppression_list_history_source')
]) }}

, final AS ( 

    SELECT
        {{ dbt_utils.generate_surrogate_key(['iterable_campaign_history_source.campaign_id','iterable_campaign_history_source.campaign_updated_at']) }} AS iterable_campaign_unique_id,
        iterable_campaign_history_source.campaign_id AS iterable_campaign_id,
        iterable_campaign_history_source.campaign_updated_at AS iterable_campaign_updated_at,
        iterable_campaign_history_source.campaign_template_id AS iterable_campaign_template_id,
        iterable_campaign_history_source.recurring_campaign_id AS iterable_recurring_campaign_id,
        iterable_campaign_history_source.campaign_state AS iterable_campaign_state,
        iterable_campaign_history_source.campaign_created_at AS iterable_campaign_created_at,
        iterable_campaign_history_source.campaign_created_by_user_id AS iterable_campaign_created_by_user_id,
        iterable_campaign_history_source.campaign_ended_at AS iterable_campaign_ended_at,
        iterable_campaign_history_source.campaign_name AS iterable_campaign_name,
        iterable_campaign_history_source.campaign_type AS iterable_campaign_type,
        iterable_campaign_history_source.campaign_message_medium AS iterable_campaign_message_medium,
        iterable_campaign_history_source.campaign_workflow_id AS iterable_campaign_workflow_id,
        ARRAY_AGG(iterable_campaign_list_user_history_source.campaign_list_id) AS iterable_campaign_list_ids,
        ARRAY_AGG(iterable_campaign_suppression_list_history_source.campaign_suppressed_list_id) AS iterable_campaign_suppression_list_ids
    FROM iterable_campaign_history_source
    LEFT JOIN iterable_campaign_list_user_history_source
        ON iterable_campaign_history_source.campaign_id=iterable_campaign_list_user_history_source.campaign_id
            AND iterable_campaign_history_source.campaign_updated_at=iterable_campaign_list_user_history_source.campaign_updated_at
    LEFT JOIN iterable_campaign_suppression_list_history_source
        ON iterable_campaign_history_source.campaign_id=iterable_campaign_suppression_list_history_source.campaign_id
            AND iterable_campaign_history_source.campaign_updated_at=iterable_campaign_suppression_list_history_source.campaign_updated_at
    {{dbt_utils.group_by(n=13)}}

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-24"
) }}