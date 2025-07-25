{{ simple_cte([
    ('source', 'prep_support_ticket'),
    ('ticket_sla_policy', 'zendesk_fivetran_ticket_sla_policy_source'),
    ('sla_policy_metrics', 'zendesk_fivetran_sla_policy_metric_history_source'),
    ('sla_policy_names', 'zendesk_fivetran_sla_policy_history_source')
]) }},

-- Get default SLA targets for Standard Support first reply time by priority
standard_support_defaults AS (

  SELECT DISTINCT
    sla_policy_metrics.metric_priority,
    (sla_policy_metrics.sla_target_minutes / 60) AS sla_target_hours,
    sla_policy_names.sla_policy_title AS sla_policy_title
  FROM sla_policy_metrics
  LEFT JOIN sla_policy_names 
    ON sla_policy_metrics.sla_policy_id = sla_policy_names.sla_policy_id
  WHERE sla_policy_metrics.metric_type = 'first_reply_time'
    AND sla_policy_names.sla_policy_title LIKE 'Standard Support%'
  QUALIFY ROW_NUMBER() OVER (
      PARTITION BY sla_policy_metrics.metric_priority 
      ORDER BY sla_policy_metrics.sla_policy_updated_at DESC
    ) = 1

),

-- Get default SLA targets for Priority Support first reply time by priority  
priority_support_defaults AS (

  SELECT DISTINCT
    sla_policy_metrics.metric_priority,
    (sla_policy_metrics.sla_target_minutes / 60) AS sla_target_hours,
    sla_policy_names.sla_policy_title AS sla_policy_title
  FROM sla_policy_metrics
  LEFT JOIN sla_policy_names 
    ON sla_policy_metrics.sla_policy_id = sla_policy_names.sla_policy_id
  WHERE sla_policy_metrics.metric_type = 'first_reply_time'
    AND sla_policy_names.sla_policy_title LIKE 'Priority Support%'
  QUALIFY ROW_NUMBER() OVER (
      PARTITION BY sla_policy_metrics.metric_priority 
      ORDER BY sla_policy_metrics.sla_policy_updated_at DESC
    ) = 1
    
),

-- Get the first reply time SLA target for each ticket
-- ONLY consider FRT policies, ignore NRT policies completely
ticket_first_reply_sla_targets AS (

  SELECT
    source.dim_support_ticket_id,
    source.ticket_priority,
    
    -- Use explicit FRT SLA policy if available, otherwise use defaults based on priority
    CASE 
      -- Only use explicit SLA if it's specifically an FRT policy
      WHEN sla_policy_metrics.sla_target_minutes IS NOT NULL 
        AND sla_policy_names.sla_policy_title LIKE '%FRT%'
        THEN (sla_policy_metrics.sla_target_minutes / 60)
      -- For high/urgent priority tickets, use Priority Support defaults
      WHEN source.ticket_priority IN ('high', 'urgent') 
        THEN priority_support_defaults.sla_target_hours
      -- For low/normal priority tickets, use Standard Support defaults
      WHEN source.ticket_priority IN ('low', 'normal') 
        THEN standard_support_defaults.sla_target_hours
      -- Fallback to standard support
      ELSE standard_support_defaults.sla_target_hours
    END AS first_reply_time_sla_target_hours
    
  FROM source
  LEFT JOIN ticket_sla_policy
    ON source.dim_support_ticket_id = ticket_sla_policy.ticket_id
  LEFT JOIN sla_policy_names
    ON ticket_sla_policy.sla_policy_id = sla_policy_names.sla_policy_id
  LEFT JOIN sla_policy_metrics
    ON ticket_sla_policy.sla_policy_id = sla_policy_metrics.sla_policy_id
    AND sla_policy_metrics.metric_type = 'first_reply_time'
    AND source.ticket_priority = sla_policy_metrics.metric_priority
    AND sla_policy_names.sla_policy_title LIKE '%FRT%'  -- Only join FRT policies
  -- Join defaults based on priority
  LEFT JOIN priority_support_defaults
    ON source.ticket_priority = priority_support_defaults.metric_priority
  LEFT JOIN standard_support_defaults
    ON source.ticket_priority = standard_support_defaults.metric_priority
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY source.dim_support_ticket_id 
    ORDER BY 
      sla_policy_metrics.sla_policy_updated_at DESC NULLS LAST, 
      ticket_sla_policy.policy_applied_at DESC NULLS LAST
    ) = 1

),

-- Get the SLA policy title - only show FRT policies for first reply calculations
ticket_sla_policy_at_first_reply AS (

  SELECT
    source.dim_support_ticket_id,
    CASE 
      -- Use FRT policy name if available
      WHEN sla_policy_names.sla_policy_title IS NOT NULL 
        AND sla_policy_names.sla_policy_title LIKE '%FRT%'
        THEN sla_policy_names.sla_policy_title
      -- Otherwise use appropriate default based on priority
      WHEN source.ticket_priority IN ('high', 'urgent') 
        THEN priority_support_defaults.sla_policy_title
      ELSE standard_support_defaults.sla_policy_title
    END AS ticket_sla_policy_at_first_reply
    
  FROM source
  LEFT JOIN ticket_sla_policy
    ON source.dim_support_ticket_id = ticket_sla_policy.ticket_id
  LEFT JOIN sla_policy_names
    ON ticket_sla_policy.sla_policy_id = sla_policy_names.sla_policy_id
    AND sla_policy_names.updated_at <= COALESCE(source.first_reply_at, source.created_at)
    AND sla_policy_names.sla_policy_title LIKE '%FRT%'  -- Only consider FRT policies
  LEFT JOIN priority_support_defaults
    ON source.ticket_priority = priority_support_defaults.metric_priority
  LEFT JOIN standard_support_defaults
    ON source.ticket_priority = standard_support_defaults.metric_priority
  WHERE source.first_reply_at IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY source.dim_support_ticket_id 
    ORDER BY sla_policy_names.updated_at DESC NULLS LAST, ticket_sla_policy.policy_applied_at DESC NULLS LAST
  ) = 1

),

final AS (

  SELECT 
    source.*,
    ticket_first_reply_sla_targets.first_reply_time_sla_target_hours,
    
    -- Boolean indicating whether the first reply SLA was achieved
    CASE 
      WHEN ticket_first_reply_sla_targets.first_reply_time_sla_target_hours IS NULL THEN NULL
      WHEN source.first_reply_time_hours IS NULL THEN NULL
      WHEN source.first_reply_time_hours <= ticket_first_reply_sla_targets.first_reply_time_sla_target_hours THEN TRUE
      ELSE FALSE
    END AS was_first_reply_sla_achieved,

    -- SLA policy title (only shows FRT policies or defaults)
    ticket_sla_policy_at_first_reply.ticket_sla_policy_at_first_reply

  FROM source
  LEFT JOIN ticket_first_reply_sla_targets
    ON source.dim_support_ticket_id = ticket_first_reply_sla_targets.dim_support_ticket_id
  LEFT JOIN ticket_sla_policy_at_first_reply
    ON source.dim_support_ticket_id = ticket_sla_policy_at_first_reply.dim_support_ticket_id

)

SELECT * 
FROM final