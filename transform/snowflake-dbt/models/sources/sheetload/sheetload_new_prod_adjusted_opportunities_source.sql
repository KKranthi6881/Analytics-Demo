WITH source AS (

        SELECT 
            * EXCLUDE (CALC_QUOTES_CHARGE_AMOUNT, TOTAL_USERS),
            CALC_QUOTES_CHARGE_AMOUNT::NUMBER AS CALC_QUOTES_CHARGE_AMOUNT,
            TOTAL_USERS::NUMBER AS TOTAL_USERS
        FROM {{ source('sheetload','new_prod_adjusted_opportunities') }}

        )
        SELECT * 
        FROM source
