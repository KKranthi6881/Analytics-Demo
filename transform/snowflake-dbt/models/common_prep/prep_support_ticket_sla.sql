{{ simple_cte([
    ('source', 'prep_support_ticket'),
    ('ticket_sla_policy', 'zendesk_fivetran_ticket_sla_policy_source'),
    ('sla_policy_metrics', 'zendesk_fivetran_sla_policy_metric_history_source'),
    ('sla_policy_names', 'zendesk_fivetran_sla_policy_history_source')
]) }},

-- Get the first reply time SLA target for each ticket based on its priority and applied SLA policy
ticket_sla_targets AS (

  SELECT
    source.dim_support_ticket_id,
    (sla_policy_metrics.sla_target_minutes / 60) AS first_reply_time_sla_target_hours,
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

-- Get the SLA policy title that was active at the time of first reply
ticket_sla_policy_at_first_reply AS (

  SELECT
    source.dim_support_ticket_id,
    sla_policy_names.sla_policy_title AS ticket_sla_policy_at_first_reply
    
  FROM source
  LEFT JOIN ticket_sla_policy
    ON source.dim_support_ticket_id = ticket_sla_policy.ticket_id
  LEFT JOIN sla_policy_names
    ON ticket_sla_policy.sla_policy_id = sla_policy_names.sla_policy_id
    AND sla_policy_names.updated_at <= COALESCE(source.first_reply_at, source.created_at) -- Policy must be active at or before first reply time
  WHERE source.first_reply_at IS NOT NULL -- Only for tickets that have a first reply
  -- Get the most recent policy that was active at the time of first reply
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY source.dim_support_ticket_id 
    ORDER BY sla_policy_names.updated_at DESC, ticket_sla_policy.policy_applied_at DESC
  ) = 1

),

final AS (

  SELECT 
    source.*,

    ticket_sla_targets.first_reply_time_sla_target_hours,
    
    -- Boolean indicating whether the first reply SLA was achieved
    CASE 
      WHEN ticket_sla_targets.first_reply_time_sla_target_hours IS NULL THEN NULL  -- No SLA defined
      WHEN source.first_reply_time_hours IS NULL THEN NULL   -- No first reply time recorded
      WHEN source.first_reply_time_hours <= ticket_sla_targets.first_reply_time_sla_target_hours THEN TRUE
      ELSE FALSE
    END AS was_first_reply_sla_achieved,

    -- SLA policy title at time of first reply
    ticket_sla_policy_at_first_reply.ticket_sla_policy_at_first_reply

  FROM source
  LEFT JOIN ticket_sla_targets
    ON source.dim_support_ticket_id = ticket_sla_targets.dim_support_ticket_id
  LEFT JOIN ticket_sla_policy_at_first_reply
    ON source.dim_support_ticket_id = ticket_sla_policy_at_first_reply.dim_support_ticket_id

)

SELECT * 
FROM final