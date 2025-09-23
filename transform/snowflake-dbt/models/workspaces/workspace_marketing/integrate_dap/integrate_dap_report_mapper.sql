WITH source AS (

    SELECT *
    FROM {{ ref('integrate_dap_report_mapper_source') }}

)

SELECT *
FROM source
