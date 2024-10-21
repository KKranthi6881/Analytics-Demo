WITH source as (

    SELECT *

      FROM {{ source('greenhouse', 'survey_builder_questions') }}

), renamed as (

    SELECT
            --keys
            id::NUMBER            AS candidate_survey_question_id,

            --info
            value::varchar 		    AS candidate_survey_question

    FROM source

)

SELECT *
FROM renamed
