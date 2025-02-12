WITH base AS (

    SELECT *
    FROM {{ source('gitlab_dotcom', 'ci_subscriptions_projects') }}

)

{{ scd_latest_state() }}
