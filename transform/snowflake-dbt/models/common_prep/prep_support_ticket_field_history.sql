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

filtered AS (

    SELECT source.*
    FROM source 

    {% if is_incremental() %}
    -- Get tickets that had changes since the last run, then get all history for those tickets
    -- for previous value calculations
    INNER JOIN (
        SELECT DISTINCT ticket_id 
        FROM source 
        WHERE updated_at >= (SELECT MAX(updated_at) FROM {{ this }})
    ) AS recent_tickets
      ON source.ticket_id = recent_tickets.ticket_id
    
    {% endif %}

),

field_history_with_previous_value AS (
    SELECT 
        -- Primary identifiers
        ticket_id                 AS dim_support_ticket_id,
        user_id                   AS dim_support_user_id,
        updated_at,
        
        -- Field information
        field_name,
        field_value,
        
        -- Get the previous non-null field value
        LAG(field_value) IGNORE NULLS OVER (
            PARTITION BY ticket_id, field_name 
            ORDER BY updated_at, ticket_id
        ) AS previous_non_null_field_value,

        -- Get the timestamp corresponding to the previous non-null field value
        -- We use a subquery approach to find the timestamp where that value was set
        LAG(CASE WHEN field_value IS NOT NULL THEN updated_at END) IGNORE NULLS OVER (
            PARTITION BY ticket_id, field_name 
            ORDER BY updated_at, ticket_id
        ) AS previous_non_null_field_updated_at
        
    FROM filtered
),

final AS (
  
    SELECT 
        {{ dbt_utils.generate_surrogate_key([
          'dim_support_ticket_id', 
          'field_name', 
          'updated_at'
        ]) }}                                 AS fct_support_ticket_field_change_id,
        field_history_with_previous_value.*
    FROM field_history_with_previous_value
    {% if is_incremental() %}
    -- Only insert truly new records to avoid duplicates
    WHERE updated_at >= (SELECT MAX(updated_at) FROM {{ this }})
    {% endif %}
)

SELECT * 
FROM final