WITH source AS (

    SELECT *
    FROM {{ source('integrate_dap', 'report_lead_status') }}

), renamed AS (

    SELECT
        report_id::VARCHAR             AS report_id,
        lead_status::VARCHAR           AS lead_status,
        _fivetran_synced::TIMESTAMP_TZ AS _fivetran_synced,
        _fivetran_deleted::BOOLEAN     AS _fivetran_deleted
    FROM source

)

SELECT *
FROM renamed
WHERE _fivetran_deleted = FALSE
