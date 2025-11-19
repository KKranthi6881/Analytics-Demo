WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','forecast_targets') }}
),

renamed AS (
  SELECT
    line_of_business::VARCHAR AS line_of_business,
    submit_date::TIMESTAMP_TZ AS submitted_at,
    submit_by_user_id::VARCHAR AS submitted_by_user_id,
    submission_type::VARCHAR AS submission_type,
    period_type::VARCHAR AS period_type,
    period_year::NUMBER AS period_year,
    period_number::NUMBER AS period_number,
    user_id::VARCHAR AS user_id,
    is_team::BOOLEAN AS is_team,
    value::NUMBER AS forecast_target_value,
    target_amount_unit::VARCHAR AS target_amount_unit,
    line_of_business_id::VARCHAR AS line_of_business_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE submitted_at >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed