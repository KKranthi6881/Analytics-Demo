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
    SELECT TRUE -- only including for valid sql. In a full refresh we don't need recent tickets in the "filtered" CTE below.
    {% endif %}
),

filtered AS (
    SELECT source.*
    FROM source
    {% if is_incremental() %}
    -- Get tickets that had changes since the last run, then get all history for those tickets
    -- for previous value calculations
    INNER JOIN recent_tickets
        ON source.ticket_id = recent_tickets.ticket_id
    {% endif %}
),

field_history_with_previous_value AS (
    SELECT
        -- Primary identifiers
        ticket_id                                                   AS dim_support_ticket_id,
        user_id                                                     AS dim_support_user_id,
        updated_at,

        -- Field information
        field_name,
        field_value,

        -- Get the previous non-null field value
        LAG(field_value) IGNORE NULLS OVER (
            PARTITION BY ticket_id, field_name
            ORDER BY updated_at, ticket_id
        )                                                           AS previous_non_null_field_value,

        -- Get the timestamp corresponding to the previous non-null field value
        -- We use a subquery approach to find the timestamp where that value was set
        LAG(CASE WHEN field_value IS NOT NULL THEN updated_at END) IGNORE NULLS OVER (
            PARTITION BY ticket_id, field_name
            ORDER BY updated_at, ticket_id
        )                                                           AS previous_non_null_field_updated_at

    FROM filtered
),

final AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'dim_support_ticket_id',
            'field_name',
            'updated_at'
        ]) }}                                                       AS fct_support_ticket_field_change_id,
        field_history_with_previous_value.dim_support_ticket_id,
        field_history_with_previous_value.dim_support_user_id,
        field_history_with_previous_value.updated_at,
        field_history_with_previous_value.field_name,
        field_history_with_previous_value.field_value,
        field_history_with_previous_value.previous_non_null_field_value,
        field_history_with_previous_value.previous_non_null_field_updated_at
    FROM field_history_with_previous_value
)

SELECT *
FROM final