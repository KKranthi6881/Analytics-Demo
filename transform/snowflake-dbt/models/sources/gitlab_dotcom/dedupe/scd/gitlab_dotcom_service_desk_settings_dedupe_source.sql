WITH base AS (

    SELECT *
    FROM {{ source('gitlab_dotcom', 'gitlab_db_service_desk_settings') }}

)

{{ scd_latest_state() }}
