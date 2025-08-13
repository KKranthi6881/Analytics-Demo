{% set lookback_days = 120 %}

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

  SELECT
    period_name,
    start_hour_utc
  FROM
    VALUES
      ('MORNING_APAC (00:00 UTC)', 0),
      ('EVENING_AMER (04:00 UTC)', 4),
      ('MORNING_EMEA (08:00 UTC)', 8),
      ('MORNING_AMER (12:00 UTC)', 12),
      ('EVENING_APAC (16:00 UTC)', 16),
      ('EVENING_EMEA (20:00 UTC)', 20)
      AS t (period_name, start_hour_utc)

),

-- Generate date spine
date_spine AS (
  SELECT
    date_actual,
    day_name                                                                                                    AS day_of_week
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
    DATEADD('hour', snapshot_times.start_hour_utc, date_spine.date_actual)                                      AS snapshot_time,
    LAG(DATEADD('hour', snapshot_times.start_hour_utc, date_spine.date_actual))
      OVER (ORDER BY date_spine.date_actual, snapshot_times.start_hour_utc)                                     AS previous_snapshot_time
  FROM date_spine
  CROSS JOIN snapshot_times
),

-- Get active engineers
support_engineers AS (
  SELECT DISTINCT
    fct_support_ticket_field_history.field_value::NUMBER                                                       AS agent_id,
    dim_support_user.email                                                                                     AS agent_email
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
    END                                                                                                         AS form_category,
    dim_support_ticket.ticket_priority
  FROM fct_support_ticket
  LEFT JOIN dim_support_ticket
    ON fct_support_ticket.dim_support_ticket_id = dim_support_ticket.dim_support_ticket_id
  LEFT JOIN dim_support_ticket_form
    ON fct_support_ticket.dim_support_ticket_form_id = dim_support_ticket_form.dim_support_ticket_form_id
  WHERE fct_support_ticket.created_at >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
),

-- Get all assignment events (enhanced with previous assignment data)
all_assignments AS (
  SELECT
    dim_support_ticket_id,
    field_value::NUMBER                                                                                         AS engineer_id,
    previous_non_null_field_value::NUMBER                                                                       AS previous_engineer_id,
    updated_at                                                                                                  AS assignment_time,
    previous_non_null_field_updated_at                                                                          AS previous_assignment_time
  FROM fct_support_ticket_field_history
  WHERE field_name = 'assignee_id'
    AND field_value IS NOT NULL
    AND field_value::NUMBER IN (SELECT agent_id FROM support_engineers)
    AND updated_at >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
),

-- Get all status events (enhanced with previous status data)
all_status_events AS (
  SELECT
    dim_support_ticket_id,
    field_value                                                                                                 AS status_value,
    previous_non_null_field_value                                                                               AS previous_status_value,
    updated_at                                                                                                  AS status_time,
    previous_non_null_field_updated_at                                                                          AS previous_status_time
  FROM fct_support_ticket_field_history
  WHERE field_name = 'status'
    AND updated_at >= CURRENT_DATE - INTERVAL '{{ lookback_days }} days'
),

-- Get first closure time for each ticket
first_closure_times AS (
  SELECT
    dim_support_ticket_id,
    MIN(status_time)                                                                                            AS first_closure_time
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
    all_status_events.status_value                                                                              AS current_status,
    all_status_events.status_time

  FROM snapshot_moments
  INNER JOIN all_assignments
    ON all_assignments.assignment_time <= snapshot_moments.snapshot_time
  INNER JOIN all_status_events
    ON all_assignments.dim_support_ticket_id = all_status_events.dim_support_ticket_id
    AND all_status_events.status_time <= snapshot_moments.snapshot_time

  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL

      -- Get most recent assignment AND status for each ticket at each snapshot
      QUALIFY ROW_NUMBER() OVER (
        PARTITION BY
          snapshot_moments.snapshot_time,
          all_assignments.dim_support_ticket_id
        ORDER BY
          all_assignments.assignment_time DESC,
          all_status_events.status_time DESC
      ) = 1
),

-- Get current ticket state with period tracking
current_ticket_state AS (
  SELECT
    snapshot_moments.snapshot_time,
    snapshot_moments.previous_snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.period_name,
    ticket_assignment_and_status.dim_support_ticket_id,
    ticket_assignment_and_status.engineer_id,
    ticket_assignment_and_status.assignment_time,
    ticket_assignment_and_status.current_status,

    -- Was assigned during this period?
    CASE
      WHEN ticket_assignment_and_status.assignment_time > COALESCE(
          snapshot_moments.previous_snapshot_time,
          snapshot_moments.snapshot_time - INTERVAL '4 hours'
        )
        AND ticket_assignment_and_status.assignment_time <= snapshot_moments.snapshot_time
      THEN 1
      ELSE 0
    END                                                                                                         AS newly_assigned_this_period,

        -- Was assigned before this period started?
        CASE
          WHEN ticket_assignment_and_status.assignment_time <= COALESCE(
              snapshot_moments.previous_snapshot_time,
              snapshot_moments.snapshot_time - INTERVAL '4 hours'
            )
          THEN 1
          ELSE 0
        END                                                                                                     AS baseline_this_period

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
    current_ticket_state.dim_support_ticket_id,
    current_ticket_state.engineer_id,
    current_ticket_state.newly_assigned_this_period,
    current_ticket_state.baseline_this_period,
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

-- NEW: Track reassignments using all_assignments with filtering
-- Filter to only reassignment events (where previous_engineer_id exists and differs)
reassignments_per_engineer_period AS (
  SELECT
    snapshot_moments.snapshot_time,
    all_assignments.previous_engineer_id                                                                        AS from_engineer_id,
    COUNT(DISTINCT all_assignments.dim_support_ticket_id)                                                       AS reassigned_tickets
  FROM snapshot_moments
  INNER JOIN all_assignments
    ON all_assignments.assignment_time > COALESCE(
        snapshot_moments.previous_snapshot_time,
        snapshot_moments.snapshot_time - INTERVAL '4 hours'
      )
    AND all_assignments.assignment_time <= snapshot_moments.snapshot_time
  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
    AND all_assignments.previous_engineer_id IS NOT NULL  -- Must have a previous assignee
    AND all_assignments.previous_engineer_id IN (SELECT agent_id FROM support_engineers)  -- Previous assignee must be a support engineer
    AND all_assignments.engineer_id != all_assignments.previous_engineer_id  -- Actual reassignment
  GROUP BY
    snapshot_moments.snapshot_time,
    all_assignments.previous_engineer_id
),

-- Get closures by engineer and period
closures_per_engineer_period AS (
  SELECT
    closure_assignments.snapshot_time,
    closure_assignments.engineer_id,
    COUNT(DISTINCT closure_assignments.dim_support_ticket_id)                                                   AS closed_tickets
  FROM (
    SELECT
      snapshot_moments.snapshot_time,
      first_closure_times.dim_support_ticket_id,
      current_assignments_at_closure.engineer_id

    FROM snapshot_moments
    INNER JOIN first_closure_times
      ON first_closure_times.first_closure_time > COALESCE(
          snapshot_moments.previous_snapshot_time,
          snapshot_moments.snapshot_time - INTERVAL '4 hours'
        )
      AND first_closure_times.first_closure_time <= snapshot_moments.snapshot_time

    -- Find who was assigned when the ticket was closed
    INNER JOIN all_assignments AS current_assignments_at_closure
      ON first_closure_times.dim_support_ticket_id = current_assignments_at_closure.dim_support_ticket_id
      AND current_assignments_at_closure.assignment_time <= first_closure_times.first_closure_time

    WHERE snapshot_moments.previous_snapshot_time IS NOT NULL

    -- Get the assignment that was active when closed
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY
        snapshot_moments.snapshot_time,
        first_closure_times.dim_support_ticket_id
      ORDER BY current_assignments_at_closure.assignment_time DESC
    ) = 1
  ) AS closure_assignments

  GROUP BY
    closure_assignments.snapshot_time,
    closure_assignments.engineer_id
),

-- Final aggregation
final AS (
  SELECT
    active_assigned_tickets.engineer_id                                                                         AS dim_support_user_id,
    support_engineers.agent_email,
    active_assigned_tickets.snapshot_time,
    active_assigned_tickets.day_of_week,
    active_assigned_tickets.period_name,

    -- Core metrics

    -- current_active_ticket_count: Total count of active tickets assigned to this engineer at the time when the snapshot was taken
    -- The active_assigned_tickets CTE considers all tickets assigned to an engineer
    -- before or at the snapshot time, hence we perform a COUNT(*) operation.
    -- Note that this includes tickets already considered in previous snapshots
    -- so the relationship is: current_active_ticket_count = baseline_ticket_count + newly_assigned_ticket_count.
    COUNT(*)                                                                                                    AS current_active_ticket_count,

    -- baseline_ticket_count:  SUM(tickets where assignment_time <= previous_snapshot_time).
    -- we already have the count of all tickets assigned in and before this period, so
    -- we subtract the newly assigned tickets
    COUNT(*) - SUM(active_assigned_tickets.newly_assigned_this_period)                                          AS baseline_ticket_count,

    -- newly_assigned_ticket_count: SUM(tickets where assignment_time > previous_snapshot_time
    -- AND assignment_time <= current_snapshot_time)
    SUM(active_assigned_tickets.newly_assigned_this_period)                                                     AS newly_assigned_ticket_count,

    -- tickets that were closed in that snapshot period
    COALESCE(closures_per_engineer_period.closed_tickets, 0)                                                    AS closed_ticket_count,

    -- tickets that the support engineer reassigned to other engineers in that period
    COALESCE(reassignments_per_engineer_period.reassigned_tickets, 0)                                           AS reassigned_ticket_count,

    -- Status breakdown (only active tickets)
    -- count the number of assigned tickets for each status
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'new' THEN 1 END)                                  AS status_new_count,
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'open' THEN 1 END)                                 AS status_open_count,
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'pending' THEN 1 END)                              AS status_pending_count,
    COUNT(CASE WHEN active_assigned_tickets.current_status = 'hold' THEN 1 END)                                 AS status_hold_count,

    -- Priority breakdown (only active tickets)
    -- count the number of assigned tickets for each ticket priority
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'low' THEN 1 END)                                 AS priority_p4_count,
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'normal' THEN 1 END)                              AS priority_p3_count,
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'high' THEN 1 END)                                AS priority_p2_count,
    COUNT(CASE WHEN active_assigned_tickets.ticket_priority = 'urgent' THEN 1 END)                              AS priority_p1_count,

    -- Form breakdown (only active tickets)
    -- count the number of assigned tickets for each ticket form
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'BILLING' THEN 1 END)                               AS form_billing_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SUPPORT_OPS' THEN 1 END)                           AS form_support_ops_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SAAS' THEN 1 END)                                  AS form_saas_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SELF_MANAGED' THEN 1 END)                          AS form_self_managed_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'L_R' THEN 1 END)                                   AS form_l_r_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SAAS_ACCOUNT' THEN 1 END)                          AS form_saas_account_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'ALLIANCE_PARTNERS' THEN 1 END)                     AS form_alliance_partners_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'EMERGENCIES' THEN 1 END)                           AS form_emergencies_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'GITLAB_INCIDENTS' THEN 1 END)                      AS form_gitlab_incidents_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'GITLAB_DEDICATED' THEN 1 END)                      AS form_gitlab_dedicated_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'SUPPORT_INTERNAL_REQUEST' THEN 1 END)              AS form_support_internal_request_count,
    COUNT(CASE WHEN active_assigned_tickets.form_category = 'TFA_REMOVAL' THEN 1 END)                           AS form_tfa_removal_count

  FROM active_assigned_tickets
  LEFT JOIN support_engineers
    ON active_assigned_tickets.engineer_id = support_engineers.agent_id
  LEFT JOIN closures_per_engineer_period
    ON active_assigned_tickets.snapshot_time = closures_per_engineer_period.snapshot_time
    AND active_assigned_tickets.engineer_id = closures_per_engineer_period.engineer_id
  LEFT JOIN reassignments_per_engineer_period
    ON active_assigned_tickets.snapshot_time = reassignments_per_engineer_period.snapshot_time
    AND active_assigned_tickets.engineer_id = reassignments_per_engineer_period.from_engineer_id
  GROUP BY ALL

  UNION ALL

  -- Engineers with zero activity
  SELECT
    support_engineers.agent_id                                                                                  AS dim_support_user_id,
    support_engineers.agent_email,
    snapshot_moments.snapshot_time,
    snapshot_moments.day_of_week,
    snapshot_moments.period_name,
    0                                                                                                           AS current_active_ticket_count,
    0                                                                                                           AS baseline_ticket_count,
    0                                                                                                           AS newly_assigned_ticket_count,
    0                                                                                                           AS closed_ticket_count,
    0                                                                                                           AS reassigned_ticket_count,
    0                                                                                                           AS status_new_count,
    0                                                                                                           AS status_open_count,
    0                                                                                                           AS status_pending_count,
    0                                                                                                           AS status_hold_count,
    0                                                                                                           AS priority_p4_count,
    0                                                                                                           AS priority_p3_count,
    0                                                                                                           AS priority_p2_count,
    0                                                                                                           AS priority_p1_count,
    0                                                                                                           AS form_billing_count,
    0                                                                                                           AS form_support_ops_count,
    0                                                                                                           AS form_saas_count,
    0                                                                                                           AS form_self_managed_count,
    0                                                                                                           AS form_l_r_count,
    0                                                                                                           AS form_saas_account_count,
    0                                                                                                           AS form_alliance_partners_count,
    0                                                                                                           AS form_emergencies_count,
    0                                                                                                           AS form_gitlab_incidents_count,
    0                                                                                                           AS form_gitlab_dedicated_count,
    0                                                                                                           AS form_support_internal_request_count,
    0                                                                                                           AS form_tfa_removal_count
  FROM snapshot_moments
  CROSS JOIN support_engineers
  WHERE snapshot_moments.previous_snapshot_time IS NOT NULL
    AND NOT EXISTS (
      SELECT 1
      FROM active_assigned_tickets
      WHERE active_assigned_tickets.engineer_id = support_engineers.agent_id
        AND active_assigned_tickets.snapshot_time = snapshot_moments.snapshot_time
    )
)

SELECT *
FROM final