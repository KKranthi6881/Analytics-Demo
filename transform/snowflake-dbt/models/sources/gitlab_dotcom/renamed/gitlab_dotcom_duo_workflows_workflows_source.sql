WITH source AS (

    SELECT *
    FROM {{ ref('gitlab_dotcom_duo_workflows_workflows_dedupe_source') }}
    
), renamed AS (

    SELECT
      id::NUMBER                                AS duo_workflow_id,
      ai_catalog_item_version_id::NUMBER        AS ai_catalog_item_version_id,
      status::NUMBER                            AS duo_workflow_status,
      created_at::TIMESTAMP                     AS created_at,
      updated_at::TIMESTAMP                     AS updated_at,
      pre_approved_agent_privileges::VARCHAR    AS pre_approved_agent_privileges,
      allow_agent_to_request_user::BOOLEAN      AS does_allow_agent_to_request_user,
      environment::NUMBER                       AS duo_workflow_environment,
      namespace_id::NUMBER                      AS namespace_id,
      user_id::NUMBER                           AS user_id,
      project_id::NUMBER                        AS project_id,
      agent_privileges::VARCHAR                 AS agent_privileges,
      workflow_definition::VARCHAR              AS duo_workflow_definition,
      image::VARCHAR                            AS duo_workflow_image

    FROM source

)

SELECT *
FROM renamed
