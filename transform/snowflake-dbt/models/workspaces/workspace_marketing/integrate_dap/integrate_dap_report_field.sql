WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_report_field_source') }}

)

SELECT *
FROM source
