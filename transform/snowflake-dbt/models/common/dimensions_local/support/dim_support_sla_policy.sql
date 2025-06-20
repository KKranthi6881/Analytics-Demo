WITH source AS (

    SELECT *
    FROM {{ ref('prep_support_sla_policy') }}
    
)

SELECT *
FROM source