{{ simple_cte([
    ('zendesk_tickets_xf', 'zendesk_tickets_xf')
]) }},

zendesk_tickets_filtered AS (
    SELECT 
        ticket_id,
        ticket_created_at,
        ticket_form_id,
        first_reply_at,
        first_reply_time AS first_reply_time_sla,
        ticket_tags,
        ticket_priority,
        was_sla_achieved,
        was_sla_breached,
        policy_metrics_target,
        ticket_sla_policy_at_first_reply
    FROM zendesk_tickets_xf
    WHERE 
        ARRAYS_OVERLAP(
            ticket_tags, 
            ['silver', 'basic', 'starter', 'premium', 'gold', 'bronze', 'ultimate']
        )
        AND NOT ARRAYS_OVERLAP(
            ticket_tags,
            ['autoresponder_2fa', 'autoclose_nonapproved_users', 'submitted_via_gitlab_email', 
             'restricted_account_message', 'close_unmonitored_inbox']
        )
        AND ticket_form_id IN (360000818199, 360000837100, 360000803379, 334447, 426148, 4414917877650, 360001172559, 360001264259)
),

final AS (
    SELECT DISTINCT
        -- primary fields
        ticket_id,
        ticket_created_at,
        ticket_form_id,
        
        -- Dates
        DATE_TRUNC('month', ticket_created_at)::DATE AS ticket_create_month,
        first_reply_at,
        DATE_TRUNC('month', first_reply_at)::DATE AS first_reply_month,
        DATE_TRUNC('week', first_reply_at)::DATE AS first_reply_week,
        WEEK(first_reply_at) AS first_reply_week_num,
        
        -- other fields
        'captured in tableau' AS vlookup_column,
        
        -- SLA and priority mappings
        first_reply_time_sla,
        COALESCE(ticket_sla_policy_at_first_reply, 'Priority Support - FRT') AS sla_policy,
        TO_VARIANT(ticket_priority) AS priority,
        policy_metrics_target AS sla_target,
        
        -- SLA achievement flags 
        was_sla_achieved,
        was_sla_breached,
        -- tags
        ARRAY_TO_STRING(ticket_tags, ',') AS ticket_tags
        
    FROM zendesk_tickets_filtered
    WHERE 
        -- Only include tickets with valid first reply data
        first_reply_at IS NOT NULL
        AND first_reply_time_sla IS NOT NULL
)
SELECT *
FROM final