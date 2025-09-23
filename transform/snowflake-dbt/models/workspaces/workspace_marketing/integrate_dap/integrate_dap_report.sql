WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_report_source') }}

)

SELECT *
FROM source
