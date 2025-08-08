WITH source AS (

    SELECT *
    FROM {{ source('sheetload', 'adaptive_headcount_reporting') }}

), renamed AS (

    SELECT
      include_in_sales_strat_report::VARCHAR                 AS include_in_sales_strat_report,
      bhr_id::VARCHAR                                        AS bhr_id,
      fp_a_position_id::VARCHAR                              AS fp_a_position_id,
      ghp_id::VARCHAR                                        AS ghp_id,
      level::VARCHAR                                         AS level,
      country::VARCHAR                                       AS country,
      start_date::DATE                                       AS start_date,
      end_date::DATE                                         AS end_date,
      planned_hiring_date::DATE                              AS planned_hiring_date,
      hire_status::VARCHAR                                   AS hire_status,
      employee_name::VARCHAR                                 AS employee_name,
      bhr_job_title::VARCHAR                                 AS bhr_job_title,
      hc_type::VARCHAR                                       AS hc_type,
      hiring_manager::VARCHAR                                AS hiring_manager,
      sales_geo::VARCHAR                                     AS sales_geo,
      sales_region::VARCHAR                                  AS sales_region,
      sales_area::VARCHAR                                    AS sales_area,
      sales_segment::VARCHAR                                 AS sales_segment,
      sales_role_type::VARCHAR                               AS sales_role_type,
      sales_territory::VARCHAR                               AS sales_territory,
      temp_employee_id::VARCHAR                              AS temp_employee_id
    FROM source

)

SELECT *
FROM renamed

