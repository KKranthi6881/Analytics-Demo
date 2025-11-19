WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','forecast_submissions_history') }}
),

renamed AS (
  SELECT
    line_of_business::VARCHAR AS line_of_business,
    submit_date::TIMESTAMP_TZ AS submitted_at,
    submit_by_user_id::VARCHAR AS submitted_by_user_id,
    week::NUMBER AS week_number,
    period_type::VARCHAR AS period_type,
    period_year::NUMBER AS period_year,
    period_number::VARCHAR AS period_number,
    user_id::VARCHAR AS user_id,
    is_team::BOOLEAN AS is_team,
    value::NUMBER AS forecast_submission_value,
    forecast_amount_unit::VARCHAR AS forecast_amount_unit,
    forecast_category_name::VARCHAR AS forecast_category_name,
    notes::VARCHAR AS forecast_submission_notes,
    submission_type::VARCHAR AS submission_type,
    line_of_business_id::VARCHAR AS line_of_business_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE submitted_at >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed