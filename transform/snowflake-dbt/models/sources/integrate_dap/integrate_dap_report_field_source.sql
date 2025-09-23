WITH source AS (

    SELECT *
    FROM {{ source('integrate_dap', 'report_field') }}

), renamed AS (

    SELECT
        report_id::VARCHAR             AS report_id,
        field::VARIANT                 AS field,
        _fivetran_synced::TIMESTAMP_TZ AS _fivetran_synced,
        _fivetran_deleted::BOOLEAN     AS _fivetran_deleted
    FROM source

)

SELECT *
FROM renamed
WHERE _fivetran_deleted = FALSE
