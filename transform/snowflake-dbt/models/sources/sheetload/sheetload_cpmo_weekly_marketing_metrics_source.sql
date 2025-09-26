WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'cpmo_weekly_marketing_metrics') }}

), 

renamed AS (

  SELECT
      report_cadence::VARCHAR,
      report_date::DATE,
      kpi_name::VARCHAR,
      kpi_value::NUMBER
  FROM source

)
SELECT *
FROM renamed