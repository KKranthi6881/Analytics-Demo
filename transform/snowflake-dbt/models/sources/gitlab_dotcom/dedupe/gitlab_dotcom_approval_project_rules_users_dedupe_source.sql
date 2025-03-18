WITH base AS (

    SELECT *
    FROM {{ source('gitlab_dotcom', 'approval_project_rules_users') }}

)

{{ scd_latest_state() }}