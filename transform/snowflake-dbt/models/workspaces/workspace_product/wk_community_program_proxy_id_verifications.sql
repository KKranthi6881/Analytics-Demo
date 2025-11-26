
WITH source AS (

  SELECT {{ hash_sensitive_columns('customers_db_community_program_proxy_id_verifications_source') }}
  FROM {{ ref('customers_db_community_program_proxy_id_verifications_source') }}

), prepared AS (

  SELECT *
  FROM source

)

{{ dbt_audit(
    cte_ref="prepared",
    created_by="@duo-developer",
    updated_by="@duo-developer",
    created_date="2025-11-26",
    updated_date="2025-11-26"
) }}
