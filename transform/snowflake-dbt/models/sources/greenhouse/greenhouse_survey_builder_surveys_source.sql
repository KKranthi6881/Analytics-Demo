WITH source AS (

  SELECT *

  FROM {{ source('greenhouse', 'survey_builder_surveys') }}

),

renamed AS (

  SELECT
    --keys
    id::NUMBER              AS question_id,
    organization_id::NUMBER AS organization_id,

    --info
    key::VARCHAR            AS key,
    active:BOOLEAN          AS is_survey_active,
    activated_at::TIMESTAMP AS activated_at,
    created_at::TIMESTAMP   AS created_at,
    updated_at::TIMESTAMP   AS updated_at

  FROM source

)

SELECT *
FROM renamed
