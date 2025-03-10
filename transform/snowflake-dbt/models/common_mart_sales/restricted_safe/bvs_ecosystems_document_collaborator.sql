{{ config({
        "materialized": "table",
        "transient": false
    })
}}


WITH base AS (

  SELECT id,
         collaborators
  FROM {{ ref('ecosystems_document') }}

), extracted AS (

  SELECT id                            AS id,
         try_parse_json(collaborators) AS collaborators
    FROM base

), formatted AS (

  SELECT id                               AS document_id,
         VALUE:"id"::NUMBER               AS collaborator_id,
         VALUE:"accessLevel"::VARCHAR     AS access_level,
         VALUE:"documentVisible"::BOOLEAN AS document_visible,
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
