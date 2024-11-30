WITH base AS (

    SELECT *
    FROM {{ ref('fct_available_to_renew_snapshot') }} 

)

SELECT *
FROM base