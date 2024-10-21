WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'marketo_lead_scores') }}

), renamed AS (

    SELECT
        "activity_type"::VARCHAR AS activity_type,
        "scored_action"::VARCHAR AS scored_action,
        "current_score"::FLOAT AS current_score,
        "previous_score"::FLOAT AS previous_score,
        "test_score"::FLOAT AS test_score
    FROM source

)

SELECT *
FROM renamed
