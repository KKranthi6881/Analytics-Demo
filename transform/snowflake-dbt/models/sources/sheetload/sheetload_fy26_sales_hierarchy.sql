WITH source AS (

    SELECT
      user_role_name::VARCHAR   AS user_role_name,
      role_level_1::VARCHAR     AS role_level_1,
      role_level_2::VARCHAR     AS role_level_2,
      role_level_3::VARCHAR     AS role_level_3,
      NULL                      AS role_level_4,
      NULL                      AS role_level_5,
      user_type::VARCHAR        AS user_type,
      geo::VARCHAR              AS geo,
      business_unit::VARCHAR    AS business_unit,
      region::VARCHAR           AS region,
      area::VARCHAR             AS area,
      role_type::VARCHAR        AS role_type,
      segment::VARCHAR          AS segment	
    FROM {{ source('sheetload', 'fy26_sales_hierarchy') }}

)

SELECT *
FROM source
