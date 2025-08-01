WITH source AS (

        SELECT * 
        FROM {{ source('sheetload','new_prod_adjusted_opportunities') }}

        )
        SELECT * 
        FROM source
