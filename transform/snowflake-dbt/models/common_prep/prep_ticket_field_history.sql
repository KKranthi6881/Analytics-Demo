{{
  config(
    materialized = 'incremental',
    unique_key = 'fct_ticket_field_change_id',
    on_schema_change = 'sync_all_columns'
  )
}}

WITH source AS (

    SELECT *
    FROM {{ ref('zendesk_fivetran_ticket_field_history_source') }}

),

field_history_with_previous AS (
    SELECT 
        -- Primary identifiers
        ticket_id,
        user_id,
        updated_at,
        
        -- Field information
        field_name,
        field_value,
        
        -- Calculate previous field value & update time
        LAG(field_value) OVER (
            PARTITION BY ticket_id, field_name 
            ORDER BY updated_at, ticket_id
        ) AS previous_field_value,

        LAG(updated_at) OVER (
            PARTITION BY ticket_id, field_name 
            ORDER BY updated_at, ticket_id
        ) AS previous_field_updated_at
        
    FROM source
),

final AS (
  
    SELECT 
        {{ dbt_utils.generate_surrogate_key([
          'ticket_id', 'field_name', 'updated_at'
        ]) }} AS fct_ticket_field_change_id,
        
        -- Foreign keys for dimensional modeling
        ticket_id AS dim_ticket_id,
        user_id AS dim_support_user_id,
        
        -- Field change details
        field_name,
        field_value,
        previous_field_value,
        
        -- Date/time information
        updated_at,
        previous_field_updated_at

        
    FROM field_history_with_previous
)

SELECT * 
FROM final