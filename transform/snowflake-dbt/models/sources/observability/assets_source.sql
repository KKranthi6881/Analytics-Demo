WITH source AS (

    SELECT *
    FROM {{ source('monte_carlo_prod_data_exports', 'assets') }}

), renamed AS (

    SELECT
     *
    FROM source

)

SELECT *
FROM renamed