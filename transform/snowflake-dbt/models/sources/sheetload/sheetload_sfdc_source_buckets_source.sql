WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'sfdc_source_buckets') }}

)

SELECT *
FROM source