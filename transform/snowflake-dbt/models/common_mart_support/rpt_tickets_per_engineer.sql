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
    fct_support_ticket_field_history.field_value::NUMBER AS agent_id
  FROM fct_support_ticket_field_history
  INNER JOIN dim_support_user 
    ON fct_support_ticket_field_history.field_value::NUMBER = dim_support_user.dim_support_user_id
  WHERE fct_support_ticket_field_history.field_name = 'assignee_id'
    AND fct_support_ticket_field_history.updated_at >= CURRENT_DATE - INTERVAL '30 days'
    AND dim_support_user.email LIKE '%@gitlab.com'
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
    snapshot_moments.snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.region,
    snapshot_moments.period_name,
    snapshot_moments.local_time,
    assignment_events.assignee_id AS agent_id,
    assignment_events.dim_support_ticket_id,
    ticket_attributes.ticket_status,
    ticket_attributes.ticket_priority,
    ticket_attributes.form_category
  FROM snapshot_moments
  CROSS JOIN assignment_events
  LEFT JOIN ticket_attributes ON assignment_events.dim_support_ticket_id = ticket_attributes.dim_support_ticket_id
  
  WHERE assignment_events.event_type = 'ASSIGNED'
    AND assignment_events.event_time <= snapshot_moments.snapshot_time
    -- Ensure ticket is still assigned at snapshot time (not later unassigned)
    AND NOT EXISTS (
      SELECT 1 FROM assignment_events assignment_events_later
      WHERE assignment_events_later.dim_support_ticket_id = assignment_events.dim_support_ticket_id
        AND assignment_events_later.event_time > assignment_events.event_time
        AND assignment_events_later.event_time <= snapshot_moments.snapshot_time
        AND (assignment_events_later.event_type = 'UNASSIGNED' OR assignment_events_later.assignee_id != assignment_events.assignee_id)
    )
    -- Only include tickets that were created before the snapshot
    AND ticket_attributes.created_at <= snapshot_moments.snapshot_time
    -- Only count active tickets (new, open, pending) - this gives you the running total
    AND ticket_attributes.ticket_status IN ('new', 'open', 'pending')
),

-- Aggregate workload metrics by agent and snapshot
final AS (
  SELECT 
    tickets_at_snapshot.agent_id AS dim_support_user_id,
    tickets_at_snapshot.snapshot_time,
    tickets_at_snapshot.day_of_week,
    tickets_at_snapshot.region,
    tickets_at_snapshot.period_name,
    tickets_at_snapshot.local_time,
    
    -- Total active tickets (new, open, pending) - this is your running total
    COUNT(DISTINCT tickets_at_snapshot.dim_support_ticket_id) AS total_tickets,
    
    -- Ticket counts by state (only active states since we filtered above)
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.ticket_status = 'new' THEN tickets_at_snapshot.dim_support_ticket_id END) AS state_new,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.ticket_status = 'open' THEN tickets_at_snapshot.dim_support_ticket_id END) AS state_open,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.ticket_status = 'pending' THEN tickets_at_snapshot.dim_support_ticket_id END) AS state_pending,
    
    -- Ticket counts by priority
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.ticket_priority = 'low' THEN tickets_at_snapshot.dim_support_ticket_id END) AS p_low,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.ticket_priority = 'normal' THEN tickets_at_snapshot.dim_support_ticket_id END) AS p_normal,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.ticket_priority = 'high' THEN tickets_at_snapshot.dim_support_ticket_id END) AS p_high,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.ticket_priority = 'urgent' THEN tickets_at_snapshot.dim_support_ticket_id END) AS p_urgent,
    
    -- Ticket counts by form category
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'BILLING' THEN tickets_at_snapshot.dim_support_ticket_id END) AS billing,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'SUPPORT_OPS' THEN tickets_at_snapshot.dim_support_ticket_id END) AS support_ops,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'SAAS' THEN tickets_at_snapshot.dim_support_ticket_id END) AS saas,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'SELF_MANAGED' THEN tickets_at_snapshot.dim_support_ticket_id END) AS self_managed,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'L_R' THEN tickets_at_snapshot.dim_support_ticket_id END) AS l_r,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'SAAS_ACCOUNT' THEN tickets_at_snapshot.dim_support_ticket_id END) AS saas_account,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'ALLIANCE_PARTNERS' THEN tickets_at_snapshot.dim_support_ticket_id END) AS alliance_partners,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'EMERGENCIES' THEN tickets_at_snapshot.dim_support_ticket_id END) AS emergencies,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'GITLAB_INCIDENTS' THEN tickets_at_snapshot.dim_support_ticket_id END) AS gitlab_incidents,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'GITLAB_DEDICATED' THEN tickets_at_snapshot.dim_support_ticket_id END) AS gitlab_dedicated,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'SUPPORT_INTERNAL_REQUEST' THEN tickets_at_snapshot.dim_support_ticket_id END) AS support_internal_request,
    COUNT(DISTINCT CASE WHEN tickets_at_snapshot.form_category = 'TFA_REMOVAL' THEN tickets_at_snapshot.dim_support_ticket_id END) AS tfa_removal
    
  FROM tickets_at_snapshot
  GROUP BY 1, 2, 3, 4, 5, 6
  
  UNION ALL
  
  -- Include engineers with zero active tickets for each snapshot
  SELECT 
    support_engineers.agent_id AS dim_support_user_id,
    snapshot_moments.snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.region,
    snapshot_moments.period_name,
    snapshot_moments.local_time,
    0 AS total_tickets,
    0 AS state_new,
    0 AS state_open,
    0 AS state_pending,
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
    0 AS tfa_removal
  FROM support_engineers
  CROSS JOIN snapshot_moments
  WHERE NOT EXISTS (
      SELECT 1 FROM tickets_at_snapshot
      WHERE tickets_at_snapshot.agent_id = support_engineers.agent_id
        AND tickets_at_snapshot.snapshot_time = snapshot_moments.snapshot_time
        AND tickets_at_snapshot.region = snapshot_moments.region
    )
)

SELECT *
FROM final
ORDER BY dim_support_user_id, snapshot_time