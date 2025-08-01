{{ simple_cte([
    ('fct_support_ticket', 'fct_support_ticket'),
    ('fct_support_ticket_field_history', 'fct_support_ticket_field_history'),
    ('dim_support_user', 'dim_support_user'),
    ('dim_support_ticket', 'dim_support_ticket'),
    ('dim_support_ticket_form', 'dim_support_ticket_form'),
    ('dim_date', 'dim_date')
]) }},

-- Define the 6 daily snapshot times for different regions
snapshot_times AS (
  SELECT region, period_name, start_hour_utc, description 
  FROM VALUES
    ('APAC', 'MORNING', 23, '9AM Brisbane (23:00 UTC)'),
    ('APAC', 'EVENING', 6, '3PM Brisbane (06:00 UTC)'),
    ('EMEA', 'MORNING', 7, '8AM Amsterdam (07:00 UTC)'),
    ('EMEA', 'EVENING', 13, '1PM Amsterdam (13:00 UTC)'),
    ('AMER', 'MORNING', 13, '5AM Pacific (13:00 UTC)'),
    ('AMER', 'EVENING', 20, '11AM Pacific (20:00 UTC)')
  AS t(region, period_name, start_hour_utc, description)
),

-- Generate date spine for the last 90 days
date_spine AS (
  SELECT 
    date_actual,
    day_name AS day_of_week
  FROM dim_date
  WHERE date_actual >= CURRENT_DATE - INTERVAL '90 days'
    AND date_actual <= CURRENT_DATE
),

-- Cross join dates with snapshot times to create all snapshot moments
snapshot_moments AS (
  SELECT 
    date_spine.date_actual,
    date_spine.day_of_week,
    snapshot_times.region,
    snapshot_times.period_name,
    snapshot_times.start_hour_utc,
    snapshot_times.description AS local_time,
    -- Create the exact snapshot timestamp
    DATEADD('hour', snapshot_times.start_hour_utc, date_spine.date_actual) AS snapshot_time
  FROM date_spine
  CROSS JOIN snapshot_times
),

-- Get active support engineers who have been assigned tickets in the past 30 days
support_engineers AS (
  SELECT DISTINCT 
    fh.field_value::NUMBER AS agent_id
  FROM fct_support_ticket_field_history fh
  INNER JOIN dim_support_user su 
    ON fh.field_value::NUMBER = su.dim_support_user_id
  WHERE fh.field_name = 'assignee_id'
    AND fh.updated_at >= CURRENT_DATE - INTERVAL '30 days'
    AND su.email LIKE '%@gitlab.com'
),

-- Get all assignment events to track when tickets were assigned/unassigned
assignment_events AS (
  SELECT 
    dim_support_ticket_id,
    field_value::NUMBER AS assignee_id,
    updated_at AS event_time,
    previous_field_value::NUMBER AS previous_assignee_id,
    CASE 
      WHEN field_value IS NOT NULL 
           AND (previous_field_value IS NULL OR previous_field_value != field_value)
        THEN 'ASSIGNED'
      WHEN previous_field_value IS NOT NULL
           AND field_value IS NULL
        THEN 'UNASSIGNED'
      ELSE 'NO_CHANGE'
    END AS event_type
  FROM fct_support_ticket_field_history
  WHERE field_name = 'assignee_id'
    AND updated_at >= CURRENT_DATE - INTERVAL '90 days'
    AND field_value IS NOT NULL -- Focus on actual assignments
),

-- Get current ticket attributes
ticket_attributes AS (
  SELECT 
    fct_support_ticket.dim_support_ticket_id,
    fct_support_ticket.assignee_id,
    fct_support_ticket.created_at,
    fct_support_ticket.updated_at,
    fct_support_ticket.solved_at,
    dim_support_ticket.ticket_status,
    dim_support_ticket.ticket_priority,
    dim_support_ticket_form.form_name,
    -- Map exact form names to standardized categories
    CASE 
      WHEN dim_support_ticket_form.form_name = 'Billing' THEN 'BILLING'
      WHEN dim_support_ticket_form.form_name = 'Support Ops' THEN 'SUPPORT_OPS'
      WHEN dim_support_ticket_form.form_name = 'SaaS' THEN 'SAAS'
      WHEN dim_support_ticket_form.form_name = 'Self-Managed' THEN 'SELF_MANAGED'
      WHEN dim_support_ticket_form.form_name = 'L&R' THEN 'L_R'
      WHEN dim_support_ticket_form.form_name = 'SaaS Account' THEN 'SAAS_ACCOUNT'
      WHEN dim_support_ticket_form.form_name = 'Alliance Partners' THEN 'ALLIANCE_PARTNERS'
      WHEN dim_support_ticket_form.form_name = 'Emergencies' THEN 'EMERGENCIES'
      WHEN dim_support_ticket_form.form_name = 'GitLab Incidents' THEN 'GITLAB_INCIDENTS'
      WHEN dim_support_ticket_form.form_name = 'GitLab Dedicated' THEN 'GITLAB_DEDICATED'
      WHEN dim_support_ticket_form.form_name = 'Support Internal Request' THEN 'SUPPORT_INTERNAL_REQUEST'
      WHEN dim_support_ticket_form.form_name = '2FA Removal' THEN 'TFA_REMOVAL'
      ELSE 'UNKNOWN_FORM'
    END AS form_category
  FROM fct_support_ticket
  LEFT JOIN dim_support_ticket
    ON fct_support_ticket.dim_support_ticket_id = dim_support_ticket.dim_support_ticket_id
  LEFT JOIN dim_support_ticket_form
    ON fct_support_ticket.dim_support_ticket_form_id = dim_support_ticket_form.dim_support_ticket_form_id
  WHERE fct_support_ticket.created_at >= CURRENT_DATE - INTERVAL '90 days'
),

-- For each snapshot moment, determine which tickets each engineer had assigned
tickets_at_snapshot AS (
  SELECT 
    sm.snapshot_time,
    sm.day_of_week,
    sm.region,
    sm.period_name,
    sm.local_time,
    ae.assignee_id AS agent_id,
    ae.dim_support_ticket_id,
    ta.ticket_status,
    ta.ticket_priority,
    ta.form_category
  FROM snapshot_moments sm
  CROSS JOIN assignment_events ae
  LEFT JOIN ticket_attributes ta ON ae.dim_support_ticket_id = ta.dim_support_ticket_id
  
  WHERE ae.event_type = 'ASSIGNED'
    AND ae.event_time <= sm.snapshot_time
    -- Ensure ticket is still assigned at snapshot time (not later unassigned)
    AND NOT EXISTS (
      SELECT 1 FROM assignment_events ae_later
      WHERE ae_later.dim_support_ticket_id = ae.dim_support_ticket_id
        AND ae_later.event_time > ae.event_time
        AND ae_later.event_time <= sm.snapshot_time
        AND (ae_later.event_type = 'UNASSIGNED' OR ae_later.assignee_id != ae.assignee_id)
    )
    -- Only include tickets that were created before the snapshot
    AND ta.created_at <= sm.snapshot_time
    -- Only count active tickets (new, open, pending) - this gives you the running total
    AND ta.ticket_status IN ('new', 'open', 'pending')
),

-- Aggregate workload metrics by agent and snapshot
final AS (
  SELECT 
    tas.agent_id,
    tas.snapshot_time,
    tas.day_of_week,
    tas.region,
    tas.period_name,
    tas.local_time,
    
    -- Total active tickets (new, open, pending) - this is your running total
    COUNT(DISTINCT tas.dim_support_ticket_id) AS total_tickets,
    
    -- Ticket counts by state (only active states since we filtered above)
    COUNT(DISTINCT CASE WHEN tas.ticket_status = 'new' THEN tas.dim_support_ticket_id END) AS state_new,
    COUNT(DISTINCT CASE WHEN tas.ticket_status = 'open' THEN tas.dim_support_ticket_id END) AS state_open,
    COUNT(DISTINCT CASE WHEN tas.ticket_status = 'pending' THEN tas.dim_support_ticket_id END) AS state_pending,
    0 AS state_solved,  -- Not included in running total
    0 AS state_closed,  -- Not included in running total
    0 AS state_hold,    -- Not included in running total
    
    -- Ticket counts by priority
    COUNT(DISTINCT CASE WHEN tas.ticket_priority = 'low' THEN tas.dim_support_ticket_id END) AS p_low,
    COUNT(DISTINCT CASE WHEN tas.ticket_priority = 'normal' THEN tas.dim_support_ticket_id END) AS p_normal,
    COUNT(DISTINCT CASE WHEN tas.ticket_priority = 'high' THEN tas.dim_support_ticket_id END) AS p_high,
    COUNT(DISTINCT CASE WHEN tas.ticket_priority = 'urgent' THEN tas.dim_support_ticket_id END) AS p_urgent,
    
    -- Ticket counts by form category
    COUNT(DISTINCT CASE WHEN tas.form_category = 'BILLING' THEN tas.dim_support_ticket_id END) AS billing,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'SUPPORT_OPS' THEN tas.dim_support_ticket_id END) AS support_ops,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'SAAS' THEN tas.dim_support_ticket_id END) AS saas,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'SELF_MANAGED' THEN tas.dim_support_ticket_id END) AS self_managed,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'L_R' THEN tas.dim_support_ticket_id END) AS l_r,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'SAAS_ACCOUNT' THEN tas.dim_support_ticket_id END) AS saas_account,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'ALLIANCE_PARTNERS' THEN tas.dim_support_ticket_id END) AS alliance_partners,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'EMERGENCIES' THEN tas.dim_support_ticket_id END) AS emergencies,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'GITLAB_INCIDENTS' THEN tas.dim_support_ticket_id END) AS gitlab_incidents,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'GITLAB_DEDICATED' THEN tas.dim_support_ticket_id END) AS gitlab_dedicated,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'SUPPORT_INTERNAL_REQUEST' THEN tas.dim_support_ticket_id END) AS support_internal_request,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'TFA_REMOVAL' THEN tas.dim_support_ticket_id END) AS tfa_removal,
    COUNT(DISTINCT CASE WHEN tas.form_category = 'UNKNOWN_FORM' THEN tas.dim_support_ticket_id END) AS unknown_form
    
  FROM tickets_at_snapshot tas
  GROUP BY 1, 2, 3, 4, 5, 6
  
  UNION ALL
  
  -- Include engineers with zero active tickets for each snapshot
  SELECT 
    se.agent_id,
    sm.snapshot_time,
    sm.day_of_week,
    sm.region,
    sm.period_name,
    sm.local_time,
    0 AS total_tickets,
    0 AS state_new,
    0 AS state_open,
    0 AS state_pending,
    0 AS state_solved,
    0 AS state_closed,
    0 AS state_hold,
    0 AS p_low,
    0 AS p_normal,
    0 AS p_high,
    0 AS p_urgent,
    0 AS billing,
    0 AS support_ops,
    0 AS saas,
    0 AS self_managed,
    0 AS l_r,
    0 AS saas_account,
    0 AS alliance_partners,
    0 AS emergencies,
    0 AS gitlab_incidents,
    0 AS gitlab_dedicated,
    0 AS support_internal_request,
    0 AS tfa_removal,
    0 AS unknown_form
  FROM support_engineers se
  CROSS JOIN snapshot_moments sm
  WHERE NOT EXISTS (
      SELECT 1 FROM tickets_at_snapshot tas
      WHERE tas.agent_id = se.agent_id
        AND tas.snapshot_time = sm.snapshot_time
        AND tas.region = sm.region
    )
)

SELECT *
FROM final
ORDER BY agent_id, snapshot_time