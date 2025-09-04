{{
  config(
    materialized = 'incremental',
    unique_key = 'fct_support_ticket_field_change_id',
    on_schema_change = 'sync_all_columns'
  )
}}

{{ simple_cte([
  ('source', 'zendesk_fivetran_ticket_field_history_source')
]) }},

-- Get tickets that had recent changes for incremental processing
recent_tickets AS (
  {% if is_incremental() %}
    SELECT DISTINCT ticket_id
    FROM source
    WHERE updated_at >= (SELECT MAX(updated_at) FROM {{ this }})
  {% else %}
    SELECT TRUE -- Full refresh - include all tickets
  {% endif %}
),

filtered AS (
  SELECT source.*
  FROM source
  WHERE source.field_name IN ('status', 'assignee_id', 'group_id')
    {% if is_incremental() %}
      AND source.ticket_id IN (
        SELECT ticket_id FROM recent_tickets
      )
    {% endif %}
),

-- Core field history processing with only essential fields
field_history_base AS (
  SELECT
    -- Primary identifiers
    filtered.ticket_id                                      AS dim_support_ticket_id,
    filtered.user_id                                        AS dim_support_user_id,
    filtered.updated_at,

    -- Field information
    filtered.field_name,
    filtered.field_value,

    -- Backward compatibility fields (for existing models that might still use them)
    LAG(filtered.field_value) IGNORE NULLS OVER (
      PARTITION BY filtered.ticket_id, filtered.field_name
      ORDER BY filtered.updated_at, filtered.ticket_id
    )                                                       AS previous_non_null_field_value,

    LAG(CASE WHEN filtered.field_value IS NOT NULL THEN filtered.updated_at END) 
      IGNORE NULLS OVER (
      PARTITION BY filtered.ticket_id, filtered.field_name
      ORDER BY filtered.updated_at, filtered.ticket_id
    )                                                       AS previous_non_null_field_updated_at,

    -- Get next change for duration calculations (only for status changes)
    CASE WHEN filtered.field_name = 'status'
        THEN LEAD(filtered.updated_at) OVER (
            PARTITION BY filtered.ticket_id, filtered.field_name
            ORDER BY filtered.updated_at, filtered.ticket_id
          )
    END                                                     AS next_field_change_at,

    -- Sequence for detecting initial assignments
    CASE WHEN filtered.field_name = 'assignee_id'
        THEN ROW_NUMBER() OVER (
            PARTITION BY filtered.ticket_id, filtered.field_name
            ORDER BY filtered.updated_at, filtered.ticket_id
          )
    END                                                     AS assignment_sequence

  FROM filtered
),

-- Create the backward-compatible base fields + surrogate key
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

-- Status events with only needed flags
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
    NULL                                                            AS is_initial_assignment,
    COALESCE(
      field_value IN ('solved', 'closed')
      AND previous_non_null_field_value NOT IN ('solved', 'closed'),
      FALSE
    )                                                               AS is_resolution_event,
    COALESCE(
      field_value IN ('new', 'open')
      AND previous_non_null_field_value IN ('solved', 'closed'),
      FALSE
    )                                                               AS is_reopen_event,

    -- Duration calculation for status changes
    COALESCE(
      DATEDIFF('minute', updated_at, next_field_change_at),
      DATEDIFF('minute', updated_at, CURRENT_TIMESTAMP())
    )                                                               AS status_duration_minutes
  FROM field_history_with_key
  WHERE field_name = 'status'
),

-- Assignment events with only needed flags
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
    'assignment_change'                      AS event_type,
    COALESCE(assignment_sequence = 1, FALSE) AS is_initial_assignment,
    FALSE                                    AS is_resolution_event,
    FALSE                                    AS is_reopen_event,
    NULL                                     AS status_duration_minutes
  FROM field_history_with_key
  WHERE field_name = 'assignee_id'
    AND field_value IS NOT NULL
),

-- Group events (minimal - just for counting)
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
    'group_change' AS event_type,
    -- Null out all flags (not needed for group events)
    NULL           AS is_initial_assignment,
    NULL           AS is_resolution_event,
    NULL           AS is_reopen_event,
    NULL           AS status_duration_minutes

  FROM field_history_with_key
  WHERE field_name = 'group_id'
    AND field_value IS NOT NULL
),

-- Union all events with simplified structure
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
