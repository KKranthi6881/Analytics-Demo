{{ config({
        "materialized": "table",
        "transient": false
    })
}}


WITH base AS (

  SELECT unique_key,
         collaborators
  FROM {{ ref('ecosystems_document') }}

), extracted AS (

  SELECT unique_key                    AS unique_key,
         try_parse_json(collaborators) AS collaborators
    FROM base

), formatted AS (

  SELECT unique_key                       AS unique_key,
         VALUE:"accessLevel"::VARCHAR     AS access_level,
         VALUE:"documentVisible"::BOOLEAN AS document_visible,
         VALUE:"id"::NUMBER               AS id,
         VALUE:"userId"::NUMBER           as user_id,
         VALUE:"username"::VARCHAR        as user_name
  FROM extracted,
  LATERAL FLATTEN(INPUT => collaborators)

)

{{ dbt_audit(
    cte_ref="formatted",
    created_by="@rbacovic",
    updated_by="@rbacovic",
    created_date="2025-03-06",
    updated_date="2025-03-06"
) }}
