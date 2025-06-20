{{
  config(
    materialized = 'incremental',
    unique_key = 'fct_support_ticket_comment_id',
    on_schema_change = 'sync_all_columns'
  )
}}

WITH source AS (

    SELECT *
    FROM {{ ref('prep_support_ticket_comment') }}

)

SELECT * 
FROM source