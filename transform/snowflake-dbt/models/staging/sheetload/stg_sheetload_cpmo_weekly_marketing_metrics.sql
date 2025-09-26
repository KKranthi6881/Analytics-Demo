WITH source AS (

    SELECT *
    FROM {{ ref('sheetload_cpmo_weekly_marketing_metrics_source') }}

), renamed AS (

    SELECT
        report_cadence,
        report_date,
        kpi_name,
        kpi_value,
        -- Add any additional transformations here as needed
        UPPER(report_cadence) AS report_cadence_standardized,
        DATE(report_date) AS report_date_clean
        
    FROM source

)

SELECT *
FROM renamed