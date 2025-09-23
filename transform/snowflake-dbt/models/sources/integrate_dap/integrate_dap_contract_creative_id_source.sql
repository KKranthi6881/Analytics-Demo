WITH source AS (

    SELECT *
    FROM {{ source('integrate_dap', 'contract_creative_id') }}

), renamed AS (

    SELECT
        contract_id::VARCHAR           AS contract_id,
        creative_id::VARCHAR           AS creative_id,
        _fivetran_synced::TIMESTAMP_TZ AS _fivetran_synced,
        _fivetran_deleted::BOOLEAN     AS _fivetran_deleted
    FROM source

)

SELECT *
FROM renamed
WHERE _fivetran_deleted = FALSE
