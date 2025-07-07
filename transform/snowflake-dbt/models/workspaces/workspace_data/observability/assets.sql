WITH source AS (

    SELECT *
    FROM {{ ref('assets_source') }}

)

SELECT *
FROM source
