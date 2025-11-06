WITH source AS (

    SELECT
      user_role_name,
      role_level_1,
      role_level_2,
      role_level_3,
      NULL AS role_level_4,
      NULL AS role_level_5,
      user_type,
      geo,
      business_unit,
      region,
      area,
      role_type,
      segment	
    FROM {{ source('sheetload', 'fy26_sales_hierarchy') }}

)

SELECT *
FROM source
