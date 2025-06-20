{{
  config(
    materialized = 'incremental',
    unique_key = 'fct_support_ticket_sla_policy_sk',
    on_schema_change = 'sync_all_columns'
  )
}}

WITH source AS (

    SELECT *
    FROM {{ ref('prep_support_ticket_sla_policy') }}

    {% if is_incremental() %}
    WHERE sla_policy_applied_at >= (SELECT MAX(sla_policy_applied_at) FROM {{ this }})
    {% endif %}
    
)

SELECT *
FROM source