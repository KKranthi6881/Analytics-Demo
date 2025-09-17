{{ simple_cte([
  ('field_events', 'prep_support_ticket_field_history'),
  ('ticket_timestamps', 'prep_support_ticket_timestamps'),
  ('ticket_source', 'zendesk_fivetran_ticket_source'),
  ('ticket_tags_source', 'zendesk_fivetran_ticket_tag_source')
]) }},

-- Calculate wait times using pre-calculated status durations from field_events
wait_durations AS (
  SELECT
    dim_support_ticket_id,

    -- Requester Wait Time: new + open + hold
    SUM(CASE WHEN LOWER(field_value) IN ('new', 'open', 'hold')
        THEN status_duration_minutes
      ELSE 0
    END) AS requester_wait_time_minutes,

    -- Customer Wait Time: new + open only  
    SUM(CASE WHEN LOWER(field_value) IN ('new', 'open')
        THEN status_duration_minutes
      ELSE 0
    END) AS customer_wait_time_minutes,

    -- Agent Wait Time: pending only
    SUM(CASE WHEN LOWER(field_value) = 'pending'
        THEN status_duration_minutes
      ELSE 0
    END) AS agent_wait_time_minutes,

    -- Hold Time
    SUM(CASE WHEN LOWER(field_value) = 'hold'
        THEN status_duration_minutes
      ELSE 0
    END) AS on_hold_time_minutes

  FROM field_events
  WHERE event_type = 'status_change'
    AND status_duration_minutes IS NOT NULL
  GROUP BY dim_support_ticket_id
),

-- Count reopens using field events
reopen_counts AS (
  SELECT
    dim_support_ticket_id,
    COUNT(*) AS reopens
  FROM field_events
  WHERE is_reopen_event = TRUE
  GROUP BY dim_support_ticket_id
),


ticket_tags AS (

  SELECT
    ticket_id           AS dim_support_ticket_id,
    -- Create a list of the tags associated with a given ticket
    COALESCE(
      LISTAGG(LOWER(tag_name), ', ')
      WITHIN GROUP (ORDER BY tag_name),
      ''
    )                   AS ticket_tags,
    -- Also create array for precise tag matching
    ARRAY_AGG(tag_name) AS ticket_tags_array
  FROM ticket_tags_source
  GROUP BY 1

),

-- Calculate resolution times with business rules
resolution_times AS (
  SELECT
    ticket_source.ticket_id                                                         AS dim_support_ticket_id,
    ticket_source.created_at,
    ticket_timestamps.first_solved_at,
    ticket_timestamps.last_solved_at,

    -- Raw resolution times
    DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_solved_at) AS raw_first_resolution_minutes,
    DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.last_solved_at)  AS raw_last_resolution_minutes,

    -- Apply business rules for autosolve adjustments to FIRST resolution
    CASE
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['skip_autosolve'::VARIANT])
        THEN DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_solved_at)
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['autosolve_ticket'::VARIANT])
        THEN GREATEST(0, DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_solved_at) - (168 * 60))
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['pending_followup_notification'::VARIANT])
        AND ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['ticket_autosolve'::VARIANT])
        THEN GREATEST(0, DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_solved_at) - (336 * 60))
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['autosolve'::VARIANT])
        THEN GREATEST(0, DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_solved_at) - (480 * 60))
      ELSE DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_solved_at)
    END                                                                             AS time_to_first_resolution_minutes,

    -- Apply business rules for autosolve adjustments to LAST resolution
    CASE
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['skip_autosolve'::VARIANT])
        THEN DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.last_solved_at)
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['autosolve_ticket'::VARIANT])
        THEN GREATEST(0, DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.last_solved_at) - (168 * 60))
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['pending_followup_notification'::VARIANT])
        AND ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['ticket_autosolve'::VARIANT])
        THEN GREATEST(0, DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.last_solved_at) - (336 * 60))
      WHEN ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['autosolve'::VARIANT])
        THEN GREATEST(0, DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.last_solved_at) - (480 * 60))
      ELSE DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.last_solved_at)
    END                                                                             AS time_to_last_resolution_minutes,

    -- Manual resolution times (no business rule adjustments)
    DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_solved_at) AS time_to_first_manual_resolution_minutes,
    DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.last_solved_at)  AS time_to_last_manual_resolution_minutes

  FROM ticket_source
  INNER JOIN ticket_timestamps
    ON ticket_source.ticket_id = ticket_timestamps.dim_support_ticket_id
  LEFT JOIN ticket_tags
    ON ticket_source.ticket_id = ticket_tags.dim_support_ticket_id
  WHERE ticket_timestamps.first_solved_at IS NOT NULL OR ticket_timestamps.last_solved_at IS NOT NULL
),

-- Calculate first reply time
first_reply_times AS (
  SELECT
    ticket_source.ticket_id                                                        AS dim_support_ticket_id,
    DATEDIFF('minute', ticket_source.created_at, ticket_timestamps.first_reply_at) AS first_reply_time_minutes
  FROM ticket_source AS ticket_source
  INNER JOIN ticket_timestamps
    ON ticket_source.ticket_id = ticket_timestamps.dim_support_ticket_id
  WHERE ticket_timestamps.first_reply_at IS NOT NULL
),

-- Count station changes using field events
station_counts AS (
  SELECT
    dim_support_ticket_id,
    -- Assignee stations
    COUNT(DISTINCT CASE WHEN event_type = 'assignment_change'
        THEN field_value::NUMBER
    END) AS assignee_station_number,
    -- Group stations  
    COUNT(DISTINCT CASE WHEN event_type = 'group_change'
        THEN field_value::NUMBER
    END) AS group_station_number
  FROM field_events
  WHERE event_type IN ('assignment_change', 'group_change')
  GROUP BY dim_support_ticket_id
),

final AS (
  SELECT
    ticket_source.ticket_id                                                  AS dim_support_ticket_id,

    -- Resolution times (calendar hours - base calculations)
    resolution_times.time_to_first_resolution_minutes,
    resolution_times.time_to_last_resolution_minutes,
    resolution_times.time_to_first_manual_resolution_minutes,
    resolution_times.time_to_last_manual_resolution_minutes,

    -- Default to first resolution for backward compatibility
    resolution_times.time_to_first_resolution_minutes                        AS time_to_resolve_minutes,
    ROUND(resolution_times.time_to_first_resolution_minutes / 60.0, 2)       AS time_to_resolve_hours,

    -- First reply time
    first_reply_times.first_reply_time_minutes,
    ROUND(first_reply_times.first_reply_time_minutes / 60.0, 2)              AS first_reply_time_hours,

    -- Wait times (calendar hours)
    COALESCE(wait_durations.requester_wait_time_minutes, 0)                  AS requester_wait_time_minutes,
    ROUND(COALESCE(wait_durations.requester_wait_time_minutes, 0) / 60.0, 2) AS requester_wait_time_hours,

    COALESCE(wait_durations.customer_wait_time_minutes, 0)                   AS customer_wait_time_minutes,
    ROUND(COALESCE(wait_durations.customer_wait_time_minutes, 0) / 60.0, 2)  AS customer_wait_time_hours,

    COALESCE(wait_durations.agent_wait_time_minutes, 0)                      AS agent_wait_time_minutes,
    ROUND(COALESCE(wait_durations.agent_wait_time_minutes, 0) / 60.0, 2)     AS agent_wait_time_hours,

    COALESCE(wait_durations.on_hold_time_minutes, 0)                         AS on_hold_time_minutes,

    -- Customer Wait Time Ratio: CWT as percentage of TTR
    IFF(
      COALESCE(resolution_times.time_to_first_resolution_minutes, 0) > 0,
      ROUND(COALESCE(wait_durations.customer_wait_time_minutes, 0)::FLOAT / resolution_times.time_to_first_resolution_minutes, 2),
      NULL
    )                                                                        AS customer_wait_time_ratio_first_resolution,
    IFF(
      COALESCE(resolution_times.time_to_last_resolution_minutes, 0) > 0,
      ROUND(COALESCE(wait_durations.customer_wait_time_minutes, 0)::FLOAT / resolution_times.time_to_last_resolution_minutes, 2),
      NULL
    )                                                                        AS customer_wait_time_ratio_last_resolution,

    -- Operational metrics
    COALESCE(reopen_counts.reopens, 0)                                       AS reopens,
    COALESCE(station_counts.assignee_station_number, 0)                      AS assignee_station_number,
    COALESCE(station_counts.group_station_number, 0)                         AS group_station_number,

    -- Business hours calculations 
    {{ calculate_business_hours_from_calendar_duration('resolution_times.time_to_first_resolution_minutes', 'ticket_source.created_at') }}        AS time_to_first_resolution_minutes_business_hours,
    {{ calculate_business_hours_from_calendar_duration('resolution_times.time_to_last_resolution_minutes', 'ticket_source.created_at') }}         AS time_to_last_resolution_minutes_business_hours,
    {{ calculate_business_hours_from_calendar_duration('first_reply_times.first_reply_time_minutes', 'ticket_source.created_at') }}               AS first_reply_time_minutes_business_hours,
    {{ calculate_business_hours_from_calendar_duration('wait_durations.requester_wait_time_minutes', 'ticket_source.created_at') }}               AS requester_wait_time_minutes_business_hours,
    {{ calculate_business_hours_from_calendar_duration('wait_durations.agent_wait_time_minutes', 'ticket_source.created_at') }}                   AS agent_wait_time_minutes_business_hours,
    {{ calculate_business_hours_from_calendar_duration('wait_durations.on_hold_time_minutes', 'ticket_source.created_at') }}                      AS on_hold_time_minutes_business_hours

  FROM ticket_source
  LEFT JOIN resolution_times
    ON ticket_source.ticket_id = resolution_times.dim_support_ticket_id
  LEFT JOIN first_reply_times
    ON ticket_source.ticket_id = first_reply_times.dim_support_ticket_id
  LEFT JOIN wait_durations
    ON ticket_source.ticket_id = wait_durations.dim_support_ticket_id
  LEFT JOIN reopen_counts
    ON ticket_source.ticket_id = reopen_counts.dim_support_ticket_id
  LEFT JOIN station_counts
    ON ticket_source.ticket_id = station_counts.dim_support_ticket_id
)

SELECT * FROM final
