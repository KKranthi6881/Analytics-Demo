WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','forecast_targets') }}
),

renamed AS (
  SELECT
    line_of_business::STRING                        AS line_of_business,
    submit_date::TIMESTAMP_TZ                       AS submit_date,
    submit_by_user_id::STRING                       AS submit_by_user_id,
    submission_type::STRING                         AS submission_type,
    period_type::STRING                             AS period_type,
    period_year::NUMBER                             AS period_year,
    period_number::NUMBER                           AS period_number,
    user_id::STRING                                 AS user_id,
    is_team::BOOLEAN                                AS is_team,
    value::NUMBER                                   AS value,
    target_amount_unit::STRING                      AS target_amount_unit,
    line_of_business_id::STRING                     AS line_of_business_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed