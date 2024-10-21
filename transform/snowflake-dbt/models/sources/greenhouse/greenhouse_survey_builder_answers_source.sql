WITH source as (

    SELECT *

      FROM {{ source('greenhouse', 'survey_builder_answers') }}

), renamed as (

    SELECT


    FROM source

)

SELECT *
FROM renamed