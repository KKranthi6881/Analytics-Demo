{{
  config(
    materialized = 'incremental',
    unique_key = 'fct_support_ticket_field_change_id',
    on_schema_change = 'sync_all_columns'
  )
}}

{{ simple_cte([
  ('source', 'zendesk_fivetran_ticket_field_history_source'),
  ('ticket_source', 'zendesk_fivetran_ticket_source')
]) }},

-- Get tickets that had recent changes for incremental processing
recent_tickets AS (
  {% if is_incremental() %}
    SELECT ticket_id
    FROM ticket_source
    WHERE updated_at >= (SELECT MAX(updated_at) FROM {{ this }})
    AND ticket_status != 'deleted'
  {% else %}
    SELECT ticket_id
    FROM ticket_source
    WHERE ticket_status != 'deleted'
  {% endif %}
),

-- Filter and clean source data
filtered_events AS ( 
  SELECT source.*
  FROM source
  INNER JOIN recent_tickets
  ON source.ticket_id = recent_tickets.ticket_id
  WHERE source.field_name IN ('status', 'assignee_id', 'group_id')
),

-- Core field history processing with enhanced validation
field_history_base AS (
  SELECT
    -- Primary identifiers
    filtered_events.ticket_id                                      AS dim_support_ticket_id,
    filtered_events.user_id                                        AS dim_support_user_id,
    filtered_events.updated_at,

    -- Field information
    filtered_events.field_name,
    filtered_events.field_value,

    LAG(filtered_events.field_value) IGNORE NULLS OVER (
      PARTITION BY filtered_events.ticket_id, filtered_events.field_name
      ORDER BY filtered_events.updated_at, filtered_events.ticket_id
    )                                                       AS previous_non_null_field_value,

    LAG(CASE WHEN filtered_events.field_value IS NOT NULL THEN filtered_events.updated_at END) 
      IGNORE NULLS OVER (
      PARTITION BY filtered_events.ticket_id, filtered_events.field_name
      ORDER BY filtered_events.updated_at, filtered_events.ticket_id
    )                                                       AS previous_non_null_field_updated_at,

    -- Get next change for duration calculations (only for status changes)
    CASE WHEN filtered_events.field_name = 'status'
        THEN LEAD(filtered_events.updated_at) OVER (
            PARTITION BY filtered_events.ticket_id, filtered_events.field_name
            ORDER BY filtered_events.updated_at, filtered_events.ticket_id
          )
    END                                                     AS next_field_change_at,

    -- Sequence for detecting initial assignments
    CASE WHEN filtered_events.field_name = 'assignee_id'
        THEN ROW_NUMBER() OVER (
            PARTITION BY filtered_events.ticket_id, filtered_events.field_name
            ORDER BY filtered_events.updated_at, filtered_events.ticket_id
          )
    END                                                     AS assignment_sequence

  FROM filtered_events
),

field_history_with_key AS (
  SELECT
    {{ dbt_utils.generate_surrogate_key([
        'dim_support_ticket_id',
        'field_name', 
        'updated_at'
    ]) }} AS fct_support_ticket_field_change_id,

    dim_support_ticket_id,
    dim_support_user_id,
    updated_at,
    field_name,
    field_value,
    previous_non_null_field_value,
    previous_non_null_field_updated_at,
    next_field_change_at,
    assignment_sequence

  FROM field_history_base
),

status_events AS (
  SELECT
    fct_support_ticket_field_change_id,
    dim_support_ticket_id,
    dim_support_user_id,
    updated_at,
    field_name,
    field_value,
    previous_non_null_field_value,
    previous_non_null_field_updated_at,
    'status_change'                                                 AS event_type,
    FALSE                                                           AS is_initial_assignment,
    COALESCE(
      field_value IN ('solved', 'closed')
      AND COALESCE(previous_non_null_field_value, 'new') NOT IN ('solved', 'closed'),
      FALSE
    )                                                               AS is_resolution_event,
    COALESCE(
      field_value IN ('new', 'open')
      AND previous_non_null_field_value IN ('solved', 'closed'),
      FALSE
    )                                                               AS is_reopen_event,
    COALESCE(
      DATEDIFF('minute', updated_at, next_field_change_at),
      DATEDIFF('minute', updated_at, CURRENT_TIMESTAMP())
    )                                                               AS status_duration_minutes

  FROM field_history_with_key
  WHERE field_name = 'status'
),

assignment_events AS (
  SELECT
    fct_support_ticket_field_change_id,
    dim_support_ticket_id,
    dim_support_user_id,
    updated_at,
    field_name,
    field_value,
    previous_non_null_field_value,
    previous_non_null_field_updated_at,
    'assignment_change'                       AS event_type,
    COALESCE(assignment_sequence = 1, FALSE)  AS is_initial_assignment,
    FALSE                                     AS is_resolution_event,
    FALSE                                     AS is_reopen_event,
    NULL                                      AS status_duration_minutes
  FROM field_history_with_key
  WHERE field_name = 'assignee_id'
    AND field_value IS NOT NULL
),

group_events AS (
  SELECT
    fct_support_ticket_field_change_id,
    dim_support_ticket_id,
    dim_support_user_id,
    updated_at,
    field_name,
    field_value,
    previous_non_null_field_value,
    previous_non_null_field_updated_at,
    'group_change'  AS event_type,
    FALSE           AS is_initial_assignment,
    FALSE           AS is_resolution_event,
    FALSE           AS is_reopen_event,
    NULL            AS status_duration_minutes

  FROM field_history_with_key
  WHERE field_name = 'group_id'
    AND field_value IS NOT NULL
),

final AS (
  SELECT *
  FROM status_events

  UNION ALL

  SELECT *
  FROM assignment_events

  UNION ALL

  SELECT *
  FROM group_events
)
SELECT * 
FROM final
