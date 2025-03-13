WITH base AS (

    SELECT *
    FROM {{ source('gitlab_dotcom', 'gitlab_db_protected_branches') }}

)

{{ scd_latest_state() }}
