WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_report_contract_id_source') }}

)

SELECT *
FROM source
