WITH source AS (

    SELECT * 
    FROM {{ source('sheetload','ae_targets') }}

)
SELECT * 
FROM source
