WITH source AS (

        SELECT * 
        FROM {{ source('sheetload','new_prod_adjustmented_opportunites') }}

        )
        SELECT * 
        FROM source
