WITH source AS (

  SELECT *

  FROM {{ ref('gitlab_dotcom_ci_builds_metadata_dedupe_source') }}

),

renamed AS (

  SELECT
    project_id              AS project_id,
    timeout                 AS timeout,
    timeout_source          AS timeout_source,
    interruptible           AS interruptible,
    config_options          AS config_options,
    config_variables        AS config_variables,
    has_exposed_artifacts   AS has_exposed_artifacts,
    id                      AS id,
    exit_code               AS exit_code
  FROM source

)


SELECT *
FROM renamed
