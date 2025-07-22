{{ simple_cte([
    ('source', 'prep_support_ticket'),
    ('ticket_sla_policy', 'zendesk_fivetran_ticket_sla_policy_source'),
    ('sla_policy_metrics', 'zendesk_fivetran_sla_policy_metric_history_source')
]) }},

-- Get the first reply time SLA target for each ticket based on its priority and applied SLA policy
ticket_sla_targets AS (

  SELECT
    source.dim_support_ticket_id,
    (sla_policy_metrics.sla_target_minutes / 60.0) AS first_reply_time_sla_hours,
    sla_policy_metrics.metric_priority,
    sla_policy_metrics.uses_business_hours,
    source.ticket_priority
    
  FROM source
  LEFT JOIN ticket_sla_policy
    ON source.dim_support_ticket_id = ticket_sla_policy.ticket_id
  LEFT JOIN sla_policy_metrics
    ON ticket_sla_policy.sla_policy_id = sla_policy_metrics.sla_policy_id
    AND sla_policy_metrics.metric_type = 'first_reply_time'
    AND source.ticket_priority = sla_policy_metrics.metric_priority  -- Match ticket priority with SLA metric priority
  WHERE sla_policy_metrics.sla_target_minutes IS NOT NULL
  -- Use QUALIFY to get the most recent SLA policy configuration per ticket
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY source.dim_support_ticket_id 
    ORDER BY sla_policy_metrics.sla_policy_updated_at DESC, ticket_sla_policy.policy_applied_at DESC
  ) = 1

),

final AS (

  SELECT 
    -- Primary identifiers
    source.dim_support_ticket_id,
    source.external_id,

    -- Foreign keys
    source.assignee_id,
    source.brand_id,
    source.forum_topic_id,
    source.dim_support_organization_id,
    source.requester_id,
    source.submitter_id,
    source.group_id,
    source.custom_status_id,
    source.problem_id,
    source.dim_support_ticket_form_id,
    source.merged_ticket_ids,
    source.followup_ids,

    -- Ticket attributes
    source.has_incidents,
    source.allow_channelback,
    source.allow_attachments,
    source.ticket_url,

    -- GitLab custom fields 
    source.ticket_weight,
    source.ces_score,

    -- Timestamps
    source.created_at,
    source.updated_at,
    source.due_at,
    source.solved_at,

    -- Flags
    source.is_public,
    source.is_assignee_ooo,
    source.is_duplicate,
    source.is_follow_up,
    source.is_2fa,
    source.is_engineering_involved,
    source.is_closed,
    source.is_reduced_effort,
    source.has_plan,

    -- Resolution information
    source.time_to_resolve_minutes,
    source.time_to_resolve_hours,
    
    -- First Reply Time
    source.first_reply_time_minutes,
    source.first_reply_time_hours,
    
    -- Wait times
    source.requester_wait_time_minutes,
    source.requester_wait_time_hours,
    source.customer_wait_time_minutes,
    source.customer_wait_time_hours,
    source.customer_wait_time_ratio,

    COALESCE(ticket_sla_targets.first_reply_time_sla_hours, NULL) AS first_reply_time_sla_hours,
    
    -- Boolean indicating whether the first reply SLA was achieved
    CASE 
      WHEN ticket_sla_targets.first_reply_time_sla_hours IS NULL THEN NULL  -- No SLA defined
      WHEN source.first_reply_time_hours IS NULL THEN NULL   -- No first reply time recorded
      WHEN source.first_reply_time_hours <= ticket_sla_targets.first_reply_time_sla_hours THEN TRUE
      ELSE FALSE
    END AS was_first_reply_sla_achieved

  FROM source
  LEFT JOIN ticket_sla_targets
    ON source.dim_support_ticket_id = ticket_sla_targets.dim_support_ticket_id

)

SELECT * 
FROM final