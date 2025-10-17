WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'parent_account_exceptions_fy27_planning') }}

)

SELECT *
FROM source
