{{
  config(
    materialized = 'incremental',
    unique_key = 'fct_support_ticket_comment_sk',
    on_schema_change = 'sync_all_columns'
  )
}}

WITH source AS (

    SELECT *
    FROM {{ ref('prep_support_ticket_comment') }}

    {% if is_incremental() %}
      WHERE created_at >= (SELECT MAX(created_at) FROM {{this}})
    {% endif %}

),

final AS (

  SELECT *
  FROM source
)

SELECT *
FROM final