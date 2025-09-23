WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_contract_source') }}

)

SELECT *
FROM source
