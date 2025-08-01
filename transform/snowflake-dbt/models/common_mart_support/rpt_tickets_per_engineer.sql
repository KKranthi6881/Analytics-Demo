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
    day_of_week_name_short AS day_of_week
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

-- Get assignee changes from field history to track when tickets were assigned/unassigned
assignee_changes AS (
  SELECT 
    dim_support_ticket_id,
    dim_support_user_id,
    updated_at,
    field_value AS new_assignee_id,
    previous_field_value AS previous_assignee_id,
    -- Determine if this is an assignment or unassignment
    CASE 
      WHEN field_value IS NOT NULL AND previous_field_value IS NULL THEN 'assigned'
      WHEN field_value IS NULL AND previous_field_value IS NOT NULL THEN 'unassigned'
      WHEN field_value != previous_field_value THEN 'reassigned'
      ELSE 'no_change'
    END AS assignment_action
  FROM fct_support_ticket_field_history
  WHERE field_name = 'assignee_id'
    AND updated_at >= CURRENT_DATE - INTERVAL '90 days'
),

-- Get current ticket states and attributes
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

-- For each snapshot moment and engineer, determine which tickets they had assigned
ticket_assignments_at_snapshot AS (
  SELECT 
    snapshot_moments.snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.region,
    snapshot_moments.period_name,
    snapshot_moments.local_time,
    support_engineers.agent_id,
    ticket_attributes.dim_support_ticket_id,
    ticket_attributes.ticket_status,
    ticket_attributes.ticket_priority,
    ticket_attributes.form_category
  FROM snapshot_moments
  CROSS JOIN support_engineers
  LEFT JOIN ticket_attributes
    ON support_engineers.agent_id = ticket_attributes.assignee_id
  LEFT JOIN assignee_changes
    ON ticket_attributes.dim_support_ticket_id = assignee_changes.dim_support_ticket_id
    AND support_engineers.agent_id = assignee_changes.new_assignee_id::NUMBER
  WHERE 
    -- Only include tickets that were created before the snapshot time
    ticket_attributes.created_at <= snapshot_moments.snapshot_time
    -- And either:
    -- 1. The ticket was assigned before the snapshot and not yet unassigned
    AND (
      (
        assignee_changes.updated_at <= snapshot_moments.snapshot_time
        AND assignee_changes.assignment_action IN ('assigned', 'reassigned')
        AND NOT EXISTS (
          SELECT 1 FROM assignee_changes ac2
          WHERE ac2.dim_support_ticket_id = assignee_changes.dim_support_ticket_id
            AND ac2.updated_at > assignee_changes.updated_at
            AND ac2.updated_at <= snapshot_moments.snapshot_time
            AND ac2.assignment_action = 'unassigned'
        )
      )
      -- 2. Or the ticket is currently assigned to this agent and was created before snapshot
      OR (
        assignee_changes.dim_support_ticket_id IS NULL
        AND ticket_attributes.assignee_id = support_engineers.agent_id
      )
    )
    -- Don't include tickets that were solved before the snapshot time
    AND (ticket_attributes.solved_at IS NULL OR ticket_attributes.solved_at > snapshot_moments.snapshot_time)
),

-- Aggregate ticket counts per engineer per snapshot
final AS (
  SELECT 
    ticket_assignments_at_snapshot.agent_id,
    ticket_assignments_at_snapshot.snapshot_time,
    ticket_assignments_at_snapshot.day_of_week,
    ticket_assignments_at_snapshot.region,
    ticket_assignments_at_snapshot.period_name,
    ticket_assignments_at_snapshot.local_time,
    
    -- Total ticket count
    COUNT(ticket_assignments_at_snapshot.dim_support_ticket_id) AS total_tickets,
    
    -- Ticket counts by state
    SUM(IFF(ticket_assignments_at_snapshot.ticket_status = 'new', 1, 0)) AS state_new,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_status = 'open', 1, 0)) AS state_open,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_status = 'pending', 1, 0)) AS state_pending,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_status = 'solved', 1, 0)) AS state_solved,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_status = 'closed', 1, 0)) AS state_closed,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_status = 'hold', 1, 0)) AS state_hold,
    
    -- Ticket counts by priority
    SUM(IFF(ticket_assignments_at_snapshot.ticket_priority = 'low', 1, 0)) AS p_low,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_priority = 'normal', 1, 0)) AS p_normal,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_priority = 'high', 1, 0)) AS p_high,
    SUM(IFF(ticket_assignments_at_snapshot.ticket_priority = 'urgent', 1, 0)) AS p_urgent,
    
    -- Ticket counts by form category (all 12 known forms)
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'BILLING', 1, 0)) AS billing,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'SUPPORT_OPS', 1, 0)) AS support_ops,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'SAAS', 1, 0)) AS saas,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'SELF_MANAGED', 1, 0)) AS self_managed,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'L_R', 1, 0)) AS l_r,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'SAAS_ACCOUNT', 1, 0)) AS saas_account,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'ALLIANCE_PARTNERS', 1, 0)) AS alliance_partners,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'EMERGENCIES', 1, 0)) AS emergencies,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'GITLAB_INCIDENTS', 1, 0)) AS gitlab_incidents,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'GITLAB_DEDICATED', 1, 0)) AS gitlab_dedicated,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'SUPPORT_INTERNAL_REQUEST', 1, 0)) AS support_internal_request,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'TFA_REMOVAL', 1, 0)) AS tfa_removal,
    SUM(IFF(ticket_assignments_at_snapshot.form_category = 'UNKNOWN_FORM', 1, 0)) AS unknown_form
    
  FROM ticket_assignments_at_snapshot
  GROUP BY 1, 2, 3, 4, 5, 6
  
  UNION ALL
  
  -- Include engineers with zero tickets for each snapshot
  SELECT 
    support_engineers.agent_id,
    snapshot_moments.snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.region,
    snapshot_moments.period_name,
    snapshot_moments.local_time,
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
  FROM support_engineers
  CROSS JOIN snapshot_moments
  WHERE NOT EXISTS (
      SELECT 1 FROM ticket_assignments_at_snapshot tas
      WHERE tas.agent_id = support_engineers.agent_id
        AND tas.snapshot_time = snapshot_moments.snapshot_time
        AND tas.region = snapshot_moments.region
    )
)

SELECT *
FROM final
ORDER BY agent_id, snapshot_time