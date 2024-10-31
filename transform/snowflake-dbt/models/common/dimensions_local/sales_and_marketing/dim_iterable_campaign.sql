SELECT
-- IDs
    iterable_campaign_unique_id,
    iterable_campaign_id,
    iterable_campaign_template_id,
    iterable_recurring_campaign_id,
    iterable_campaign_created_by_user_id,
    iterable_campaign_workflow_id,

-- Dates
    iterable_campaign_updated_at,
    iterable_campaign_updated_date,
    iterable_campaign_created_at,
    iterable_campaign_created_date,
    iterable_campaign_ended_at,
    iterable_campaign_ended_date,

-- Dimensions
    iterable_campaign_state,
    iterable_campaign_name,
    iterable_campaign_type,
    iterable_campaign_message_medium,
    iterable_campaign_list_id_array,
    iterable_campaign_suppression_list_id_array    
FROM {{ ref('prep_iterable_campaign')}}