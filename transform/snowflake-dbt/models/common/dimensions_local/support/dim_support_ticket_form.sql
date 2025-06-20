{{
  config(
    materialized = 'incremental',
    unique_key = 'dim_support_ticket_form_id',
    on_schema_change = 'sync_all_columns'
  )
}}

WITH source AS (
    SELECT *
    FROM {{ ref('prep_support_ticket_form') }}
    {% if is_incremental() %}
    WHERE updated_at >= (SELECT MAX(updated_at) FROM {{ this }})
    {% endif %}
)

SELECT *
FROM source