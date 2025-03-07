{{ config({
        "materialized": "table",
        "transient": false
    })
}}

WITH base AS (

  SELECT * EXCLUDE collaborators
  FROM {{ ref('ecosystems_document') }}

)

{{ dbt_audit(
    cte_ref="base",
    created_by="@rbacovic",
    updated_by="@rbacovic",
    created_date="2025-03-06",
    updated_date="2025-03-06"
) }}
