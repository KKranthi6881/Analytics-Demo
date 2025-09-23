WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_report_lead_status_source') }}

)

SELECT *
FROM source
