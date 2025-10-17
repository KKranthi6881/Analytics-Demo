{{
  config(
    materialized='table',
    tags=[]
  )
}}

source AS (
  SELECT
    id::NUMBER              AS customer_success_epic_id, 
    due_date, 
    use_case,
    sp_objective,
    status,
    verifiable_outcome,
    is_deleted

  FROM {{ ref('gitlab_dotcom_epics_customer_success_only_dedupe_source') }}
)

select * 
from source