WITH base AS (

  SELECT *
  FROM {{ source('gitlab_dotcom', 'ci_builds_metadata') }}

)

{{ scd_latest_state(source='base', max_column='_task_instance') }}
