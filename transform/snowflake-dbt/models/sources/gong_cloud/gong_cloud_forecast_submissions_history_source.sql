WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','forecast_submissions_history') }}
),

renamed AS (
  SELECT
    line_of_business::VARCHAR,
    submit_date::TIMESTAMP_TZ AS submitted_at,
    submit_by_user_id::VARCHAR AS submitted_by_user_id,
    week::NUMBER AS week_number,
    period_type::VARCHAR,
    period_year::NUMBER,
    period_number::VARCHAR,
    user_id::VARCHAR,
    is_team::BOOLEAN,
    value::NUMBER,
    forecast_amount_unit::VARCHAR,
    forecast_category_name::VARCHAR,
    notes::VARCHAR,
    submission_type::VARCHAR,
    line_of_business_id::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE submitted_at >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed