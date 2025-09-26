WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'cpmo_weekly_marketing_metrics') }}

), renamed AS (

    SELECT
      -- Add column transformations here based on the actual Google Sheet structure
      -- This is a placeholder structure that should be updated once the sheet structure is known
      *
      
    FROM source

)

SELECT *
FROM renamed