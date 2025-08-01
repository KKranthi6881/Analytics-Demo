WITH source AS (

        SELECT * 
        FROM {{ source('sheetload','new_prod_adjusted_opportunites') }}

        )
        SELECT * 
        FROM source
