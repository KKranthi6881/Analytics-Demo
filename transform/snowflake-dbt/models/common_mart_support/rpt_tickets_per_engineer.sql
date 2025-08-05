{% set lookback_days = 30 %}

{{ simple_cte([
    ('fct_support_ticket', 'fct_support_ticket'),
    ('fct_support_ticket_field_history', 'fct_support_ticket_field_history'),
    ('dim_support_user', 'dim_support_user'),
    ('dim_support_ticket', 'dim_support_ticket'),
    ('dim_support_ticket_form', 'dim_support_ticket_form'),
    ('dim_date', 'dim_date')
]) }},

-- Define snapshot times
snapshot_times AS (
  SELECT period_name, start_hour_utc, description 
  FROM VALUES
    ('MORNING_APAC', 0, '10AM Brisbane (00:00 UTC)'),
    ('EVENING_AMER', 4, '9PM Pacific (04:00 UTC)'),
    ('MORNING_EMEA', 8, '9AM Amsterdam (08:00 UTC)'),
    ('MORNING_AMER', 12, '5AM Pacific (12:00 UTC)'),
    ('EVENING_APAC', 16, '2AM Brisbane+1 (16:00 UTC)'),
    ('EVENING_EMEA', 20, '9PM Amsterdam (20:00 UTC)')
  AS t(period_name, start_hour_utc, description)
),

-- Generate date spine
date_spine AS (
  SELECT 
    date_actual,
    day_name AS day_of_week
  FROM dim_date
  WHERE date_actual >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
    AND date_actual <= CURRENT_DATE
),

-- Create snapshot moments
snapshot_moments AS (
  SELECT 
    date_spine.date_actual,
    date_spine.day_of_week,
    snapshot_times.period_name,
    snapshot_times.description AS local_time,
    DATEADD('hour', snapshot_times.start_hour_utc, date_spine.date_actual) AS snapshot_time,
    LAG(DATEADD('hour', snapshot_times.start_hour_utc, date_spine.date_actual)) 
        OVER (ORDER BY date_spine.date_actual, snapshot_times.start_hour_utc) AS previous_snapshot_time
  FROM date_spine
  CROSS JOIN snapshot_times
),

-- Get active engineers
support_engineers AS (
  SELECT DISTINCT 
    fct_support_ticket_field_history.field_value::NUMBER AS agent_id,
    dim_support_user.email AS agent_email
  FROM fct_support_ticket_field_history
  INNER JOIN dim_support_user 
    ON fct_support_ticket_field_history.field_value::NUMBER = dim_support_user.dim_support_user_id
  WHERE fct_support_ticket_field_history.field_name = 'assignee_id'
    AND fct_support_ticket_field_history.updated_at >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
    AND dim_support_user.email LIKE '%@gitlab.com'
),

-- Get ticket attributes
ticket_attributes AS (
  SELECT 
    fct_support_ticket.dim_support_ticket_id,
    fct_support_ticket.created_at,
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
    END AS form_category,
    dim_support_ticket.ticket_priority
  FROM fct_support_ticket
  LEFT JOIN dim_support_ticket
    ON fct_support_ticket.dim_support_ticket_id = dim_support_ticket.dim_support_ticket_id
  LEFT JOIN dim_support_ticket_form
    ON fct_support_ticket.dim_support_ticket_form_id = dim_support_ticket_form.dim_support_ticket_form_id
  WHERE fct_support_ticket.created_at >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
),

-- Get all assignment events
all_assignments AS (
  SELECT 
    dim_support_ticket_id,
    field_value::NUMBER AS engineer_id,
    updated_at AS assignment_time
  FROM fct_support_ticket_field_history
  WHERE field_name = 'assignee_id'
    AND field_value IS NOT NULL
    AND field_value::NUMBER IN (SELECT agent_id FROM support_engineers)
    AND updated_at >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
),

-- Get all status events
all_status_events AS (
  SELECT 
    dim_support_ticket_id,
    field_value AS status_value,
    updated_at AS status_time
  FROM fct_support_ticket_field_history
  WHERE field_name = 'status'
    AND updated_at >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
),

-- Get first closure time for each ticket
first_closure_times AS (
  SELECT 
    dim_support_ticket_id,
    MIN(status_time) as first_closure_time
  FROM all_status_events
  WHERE status_value IN ('solved', 'closed')
  GROUP BY dim_support_ticket_id
),

-- Get most recent assignment and status for each ticket at each snapshot
ticket_assignment_and_status AS (
  SELECT 
    snapshot_moments.snapshot_time,
    all_assignments.dim_support_ticket_id,
    all_assignments.engineer_id,
    all_assignments.assignment_time,
    all_status_events.status_value as current_status,
    all_status_events.status_time
    
  FROM snapshot_moments
  INNER JOIN all_assignments 
    ON all_assignments.assignment_time <= snapshot_moments.snapshot_time
  INNER JOIN all_status_events
    ON all_status_events.dim_support_ticket_id = all_assignments.dim_support_ticket_id
    AND all_status_events.status_time <= snapshot_moments.snapshot_time
  
  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
  
  -- Get most recent assignment AND status for each ticket at each snapshot
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY snapshot_moments.snapshot_time, all_assignments.dim_support_ticket_id 
    ORDER BY all_assignments.assignment_time DESC, all_status_events.status_time DESC
  ) = 1
),

-- NEW: Get assignments at previous snapshot
previous_snapshot_assignments AS (
  SELECT 
    snapshot_moments.snapshot_time,
    snapshot_moments.previous_snapshot_time,
    ticket_assignment_and_status.dim_support_ticket_id,
    ticket_assignment_and_status.engineer_id
  FROM snapshot_moments
  INNER JOIN ticket_assignment_and_status
    ON snapshot_moments.previous_snapshot_time = ticket_assignment_and_status.snapshot_time
  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
    AND ticket_assignment_and_status.current_status IN ('new', 'open', 'pending', 'hold')
),

-- NEW: Get assignments at current snapshot
current_snapshot_assignments AS (
  SELECT 
    snapshot_moments.snapshot_time,
    ticket_assignment_and_status.dim_support_ticket_id,
    ticket_assignment_and_status.engineer_id
  FROM snapshot_moments
  INNER JOIN ticket_assignment_and_status
    ON snapshot_moments.snapshot_time = ticket_assignment_and_status.snapshot_time
  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
    AND ticket_assignment_and_status.current_status IN ('new', 'open', 'pending', 'hold')
),

-- NEW: Track reassignments by comparing assignments between snapshots
reassignments_per_engineer_period AS (
  SELECT 
    current_snapshot_assignments.snapshot_time,
    previous_snapshot_assignments.engineer_id AS from_engineer_id,
    COUNT(DISTINCT previous_snapshot_assignments.dim_support_ticket_id) AS reassigned_tickets
  FROM previous_snapshot_assignments
  INNER JOIN current_snapshot_assignments
    ON previous_snapshot_assignments.snapshot_time = current_snapshot_assignments.snapshot_time
    AND previous_snapshot_assignments.dim_support_ticket_id = current_snapshot_assignments.dim_support_ticket_id
    AND previous_snapshot_assignments.engineer_id != current_snapshot_assignments.engineer_id  -- Different assignee = reassignment
  GROUP BY current_snapshot_assignments.snapshot_time, previous_snapshot_assignments.engineer_id
),

-- Get current ticket state with period tracking
current_ticket_state AS (
  SELECT 
    snapshot_moments.snapshot_time,
    snapshot_moments.previous_snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.period_name,
    snapshot_moments.local_time,
    ticket_assignment_and_status.dim_support_ticket_id,
    ticket_assignment_and_status.engineer_id,
    ticket_assignment_and_status.assignment_time,
    ticket_assignment_and_status.current_status,
    
    -- Was assigned during this period?
    CASE 
      WHEN ticket_assignment_and_status.assignment_time > COALESCE(snapshot_moments.previous_snapshot_time, snapshot_moments.snapshot_time - INTERVAL '4 hours')
           AND ticket_assignment_and_status.assignment_time <= snapshot_moments.snapshot_time
        THEN 1 ELSE 0 
    END AS newly_assigned_this_period
    
  FROM snapshot_moments
  INNER JOIN ticket_assignment_and_status
    ON snapshot_moments.snapshot_time = ticket_assignment_and_status.snapshot_time
  
  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
),

-- Get tickets that are currently active and assigned to our engineers
active_assigned_tickets AS (
  SELECT 
    current_ticket_state.snapshot_time,
    current_ticket_state.previous_snapshot_time,
    current_ticket_state.day_of_week,
    current_ticket_state.period_name,
    current_ticket_state.local_time,
    current_ticket_state.dim_support_ticket_id,
    current_ticket_state.engineer_id,
    current_ticket_state.newly_assigned_this_period,
    current_ticket_state.current_status,
    ticket_attributes.form_category,
    ticket_attributes.ticket_priority
    
  FROM current_ticket_state
  LEFT JOIN ticket_attributes
    ON current_ticket_state.dim_support_ticket_id = ticket_attributes.dim_support_ticket_id
  
  WHERE current_ticket_state.current_status IN ('new', 'open', 'pending', 'hold')
    AND current_ticket_state.engineer_id IN (SELECT agent_id FROM support_engineers)
    AND ticket_attributes.created_at <= current_ticket_state.snapshot_time
),

-- Get closures by engineer and period
closures_per_engineer_period AS (
  SELECT 
    closure_assignments.snapshot_time,
    closure_assignments.engineer_id,
    COUNT(DISTINCT closure_assignments.dim_support_ticket_id) as closed_tickets
  FROM (
    SELECT 
      snapshot_moments.snapshot_time,
      first_closure_times.dim_support_ticket_id,
      current_assignments_at_closure.engineer_id
      
    FROM snapshot_moments
    INNER JOIN first_closure_times 
      ON first_closure_times.first_closure_time > COALESCE(snapshot_moments.previous_snapshot_time, snapshot_moments.snapshot_time - INTERVAL '4 hours')
      AND first_closure_times.first_closure_time <= snapshot_moments.snapshot_time
    
    -- Find who was assigned when the ticket was closed
    INNER JOIN all_assignments current_assignments_at_closure
      ON current_assignments_at_closure.dim_support_ticket_id = first_closure_times.dim_support_ticket_id
      AND current_assignments_at_closure.assignment_time <= first_closure_times.first_closure_time
    
    WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
    
    -- Get the assignment that was active when closed
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY snapshot_moments.snapshot_time, first_closure_times.dim_support_ticket_id 
      ORDER BY current_assignments_at_closure.assignment_time DESC
    ) = 1
  ) closure_assignments
  
  GROUP BY closure_assignments.snapshot_time, closure_assignments.engineer_id
),

-- Final aggregation
final AS (
  SELECT 
    active_assigned_tickets.engineer_id AS dim_support_user_id,
    support_engineers.agent_email,
    active_assigned_tickets.snapshot_time,
    active_assigned_tickets.day_of_week,
    active_assigned_tickets.period_name,
    active_assigned_tickets.local_time,
    
    -- Core metrics
    COUNT(*) - SUM(active_assigned_tickets.newly_assigned_this_period) AS baseline_tickets,
    SUM(active_assigned_tickets.newly_assigned_this_period) AS newly_assigned_tickets,
    COALESCE(closures_per_engineer_period.closed_tickets, 0) AS closed_tickets,
    COALESCE(reassignments_per_engineer_period.reassigned_tickets, 0) AS reassigned_tickets, -- NEW COLUMN
    COUNT(*) AS current_active_tickets,
    
    -- Status breakdown (only active tickets)
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'new' THEN 1 END) AS status_new,
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'open' THEN 1 END) AS status_open,
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'pending' THEN 1 END) AS status_pending,
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'hold' THEN 1 END) AS status_hold,
    
    -- Priority breakdown (only active tickets)
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'low' THEN 1 END) AS priority_low,
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'normal' THEN 1 END) AS priority_normal,
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'high' THEN 1 END) AS priority_high,
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'urgent' THEN 1 END) AS priority_urgent,
    
    -- Form breakdown (only active tickets)
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'BILLING' THEN 1 END) AS form_billing,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SUPPORT_OPS' THEN 1 END) AS form_support_ops,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SAAS' THEN 1 END) AS form_saas,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SELF_MANAGED' THEN 1 END) AS form_self_managed,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'L_R' THEN 1 END) AS form_l_r,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SAAS_ACCOUNT' THEN 1 END) AS form_saas_account,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'ALLIANCE_PARTNERS' THEN 1 END) AS form_alliance_partners,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'EMERGENCIES' THEN 1 END) AS form_emergencies,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'GITLAB_INCIDENTS' THEN 1 END) AS form_gitlab_incidents,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'GITLAB_DEDICATED' THEN 1 END) AS form_gitlab_dedicated,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SUPPORT_INTERNAL_REQUEST' THEN 1 END) AS form_support_internal_request,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'TFA_REMOVAL' THEN 1 END) AS form_tfa_removal
    
  FROM active_assigned_tickets
  LEFT JOIN support_engineers ON active_assigned_tickets.engineer_id = support_engineers.agent_id
  LEFT JOIN closures_per_engineer_period 
    ON active_assigned_tickets.snapshot_time = closures_per_engineer_period.snapshot_time
    AND active_assigned_tickets.engineer_id = closures_per_engineer_period.engineer_id
  LEFT JOIN reassignments_per_engineer_period  -- NEW JOIN
    ON active_assigned_tickets.snapshot_time = reassignments_per_engineer_period.snapshot_time
    AND active_assigned_tickets.engineer_id = reassignments_per_engineer_period.from_engineer_id
  GROUP BY 1,2,3,4,5,6,9,10
  
  UNION ALL
  
  -- Engineers with zero activity
  SELECT 
    support_engineers.agent_id,
    support_engineers.agent_email,
    snapshot_moments.snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.period_name,
    snapshot_moments.local_time,
    0, 0, 0, 0, 0,    -- baseline, newly_assigned, closed, reassigned, current_active
    0, 0, 0, 0,       -- status counts
    0, 0, 0, 0,       -- priority counts  
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 -- form counts
  FROM snapshot_moments
  CROSS JOIN support_engineers
  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM active_assigned_tickets
      WHERE active_assigned_tickets.engineer_id = support_engineers.agent_id
        AND active_assigned_tickets.snapshot_time = snapshot_moments.snapshot_time
    )
)

SELECT *
FROM final