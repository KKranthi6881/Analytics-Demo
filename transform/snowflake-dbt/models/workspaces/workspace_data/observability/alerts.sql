WITH source AS (

    SELECT *
    FROM {{ ref('alerts_source') }}

)

SELECT *
FROM source
