WITH source AS (

    SELECT * 
    FROM {{ source('smb_fy26_new_logo_targets','smb_fy26_new_logo_targets') }}

), renamed AS (

    SELECT
      fiscal_quarter::VARCHAR                AS fiscal_quarter,
      role_level_1::VARCHAR                  AS role_level_1,
      sales_qualified_source_name::VARCHAR   AS sales_qualified_source_name,
      quarterly_target_smb::NUMBER           AS quarterly_target_smb
    FROM source

)

SELECT *
FROM renamed