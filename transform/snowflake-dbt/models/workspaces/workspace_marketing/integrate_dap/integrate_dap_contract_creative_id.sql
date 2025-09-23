WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_contract_creative_id_source') }}

)

SELECT *
FROM source
