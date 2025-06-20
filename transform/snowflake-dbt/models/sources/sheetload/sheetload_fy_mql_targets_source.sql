WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'fy_mql_targets') }}

)

SELECT
  fiscal_quarter::VARCHAR    AS fiscal_quarter,
  region::VARCHAR            AS region,
  report_region::VARCHAR     AS report_region,
  target::NUMBER             AS target
FROM source