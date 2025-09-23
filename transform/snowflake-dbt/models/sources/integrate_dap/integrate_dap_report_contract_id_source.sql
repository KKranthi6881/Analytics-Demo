WITH source AS (

    SELECT *
    FROM {{ source('integrate_dap', 'report_contract_id') }}

), renamed AS (

    SELECT
        report_id::VARCHAR             AS report_id,
        contract_id::VARCHAR           AS contract_id,
        _fivetran_synced::TIMESTAMP_TZ AS _fivetran_synced,
        _fivetran_deleted::BOOLEAN     AS _fivetran_deleted
    FROM source

)

SELECT *
FROM renamed
WHERE _fivetran_deleted = FALSE
