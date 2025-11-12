WITH source AS (

    SELECT
      user_role_name::VARCHAR   AS user_role_name,
      role_level_1::VARCHAR     AS user_role_level_1,
      role_level_2::VARCHAR     AS user_role_level_2,
      role_level_3::VARCHAR     AS user_role_level_3,
      NULL                      AS user_role_level_4,
      NULL                      AS user_role_level_5,
      user_type::VARCHAR        AS user_type,
      segment::VARCHAR          AS user_segment,
      geo::VARCHAR              AS user_geo,
      region::VARCHAR           AS user_region,
      area::VARCHAR             AS user_area,
      business_unit::VARCHAR    AS user_business_unit,
      role_type::VARCHAR        AS user_role_type
    FROM {{ source('sheetload', 'sales_hierarchy') }}

)

SELECT *
FROM source
