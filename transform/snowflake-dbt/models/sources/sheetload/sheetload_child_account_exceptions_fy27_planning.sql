WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'child_account_exceptions_fy27_planning') }}

)

SELECT *
FROM source
