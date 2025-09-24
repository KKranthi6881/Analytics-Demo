WITH source AS (

    SELECT * 
    FROM {{ source('sheetload','smb_fy26_new_logo_targets') }}

), renamed AS (

    SELECT
      fiscal_quarter::VARCHAR     AS fiscal_quarter,
      role_level_1::VARCHAR       AS role_level_1,
      geo_split::VARCHAR          AS geo_split,
      all_smb::NUMBER             AS all_smb,
      quarterly_target::NUMBER    AS quarterly_target
    FROM source

)

SELECT *
FROM renamed