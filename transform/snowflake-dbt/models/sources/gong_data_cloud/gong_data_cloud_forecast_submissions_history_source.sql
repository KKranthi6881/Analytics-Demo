WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','forecast_submissions_history') }}
),

renamed AS (
  SELECT
    line_of_business::STRING                        AS line_of_business,
    submit_date::TIMESTAMP_TZ                       AS submit_date,
    submit_by_user_id::STRING                       AS submit_by_user_id,
    week::NUMBER                                    AS week,
    period_type::STRING                             AS period_type,
    period_year::NUMBER                             AS period_year,
    period_number::STRING                           AS period_number,
    user_id::STRING                                 AS user_id,
    is_team::BOOLEAN                                AS is_team,
    value::NUMBER                                   AS value,
    forecast_amount_unit::STRING                    AS forecast_amount_unit,
    forecast_category_name::STRING                  AS forecast_category_name,
    notes::STRING                                   AS notes,
    submission_type::STRING                         AS submission_type,
    line_of_business_id::STRING                     AS line_of_business_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed