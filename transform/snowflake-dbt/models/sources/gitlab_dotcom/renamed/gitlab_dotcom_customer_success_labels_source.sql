{{
  config(
    materialized='table'
  )
}}

WITH source AS (
  SELECT
    id::NUMBER                   AS customer_success_epic_id, 
    due_date::DATE               AS due_date, 
    use_case::VARCHAR            AS use_case,
    sp_objective::VARCHAR        AS sp_objective,
    status::VARCHAR              AS status,
    verifiable_outcome::VARCHAR  AS verifiable_outcome,
    is_deleted::BOOLEAN          as is_deleted

  FROM {{ ref('gitlab_dotcom_epics_customer_success_only_dedupe_source') }}
)

select * 
from source