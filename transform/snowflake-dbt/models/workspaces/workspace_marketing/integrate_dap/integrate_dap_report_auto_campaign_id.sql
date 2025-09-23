WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_report_auto_campaign_id_source') }}

)

SELECT *
FROM source
