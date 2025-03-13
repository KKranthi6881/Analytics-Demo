WITH base AS (

    SELECT *
    FROM {{ source('gitlab_dotcom', 'protected_branches') }}

)

{{ scd_latest_state() }}
