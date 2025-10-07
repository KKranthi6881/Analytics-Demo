WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'cpmo_weekly_marketing_metrics') }}

), 

renamed AS (

  SELECT
      report_cadence::VARCHAR AS report_cadence,
      report_date::DATE       AS report_date,
      kpi_name::VARCHAR       AS kpi_name,
      kpi_value::NUMBER       AS kpi_value 
  FROM source

)
SELECT *
FROM renamed