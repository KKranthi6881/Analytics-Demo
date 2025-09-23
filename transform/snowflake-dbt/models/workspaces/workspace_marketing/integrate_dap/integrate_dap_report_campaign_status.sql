WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_report_campaign_status_source') }}

)

SELECT *
FROM source
