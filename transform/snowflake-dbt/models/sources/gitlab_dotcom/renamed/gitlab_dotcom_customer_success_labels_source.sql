{{
  config(
    materialized='table'
  )
}}

WITH source AS (
  SELECT
    id::NUMBER                  AS epic_id,
    due_date::DATE              AS due_date,
    use_case::VARCHAR           AS use_case,
    sp_objective::VARCHAR       AS sp_objective,
    status::VARCHAR             AS status,
    verifiable_outcome::VARCHAR AS verifiable_outcome,
    web_url::VARCHAR            AS web_url, 
    is_deleted::BOOLEAN         AS is_deleted

  FROM {{ ref('gitlab_dotcom_epics_customer_success_only_dedupe_source') }}
)

SELECT *
FROM source
