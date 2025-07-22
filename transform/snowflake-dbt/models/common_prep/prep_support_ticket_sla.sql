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
    source.*,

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