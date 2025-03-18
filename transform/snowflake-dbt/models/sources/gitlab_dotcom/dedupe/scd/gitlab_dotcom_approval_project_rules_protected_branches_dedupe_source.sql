WITH base AS (

    SELECT *
    FROM {{ source('gitlab_dotcom', 'approval_project_rules_protected_branches') }}

)

{{ scd_latest_state() }}