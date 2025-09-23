WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_list_source') }}

)

SELECT *
FROM source
