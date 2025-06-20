WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'fy_mql_targets') }}

)

SELECT *
FROM source