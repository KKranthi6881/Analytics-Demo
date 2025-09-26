WITH source AS (

    SELECT *
    FROM {{ ref('sheetload_cpmo_weekly_marketing_metrics_source') }}

), renamed AS (

    SELECT
        -- Add column transformations here based on the actual Google Sheet structure
        -- This is a placeholder structure that should be updated once the sheet structure is known
        *
        
    FROM source

)

SELECT *
FROM renamed