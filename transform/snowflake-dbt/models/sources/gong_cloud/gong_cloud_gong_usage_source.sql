WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','gong_usage') }}
),

renamed AS (
  SELECT
   user_name::VARCHAR,
   usage_date::DATE,
   recorded_calls::NUMBER,
   calls_listened_to::NUMBER,
   minutes_listened_to_calls::FLOAT,
   reviewed_calls::NUMBER,
   shared_calls::NUMBER,
   viewed_call_spotlight::NUMBER,
   interacted_with_call_spotlight::NUMBER,
   commented_on_calls::NUMBER,
   asked_anything_about_a_call::NUMBER,
   call_scorecards_given::NUMBER,
   reviewed_pipeline::NUMBER,
   conducted_follow_up_steps::NUMBER,
   inspected_deals::NUMBER,
   reviewed_deal_analytics::NUMBER,
   asked_anything_about_a_deal_or_account::NUMBER,
   viewed_analytic_reports::NUMBER,
   viewed_initiative_boards::NUMBER,
   reviewed_forecast::NUMBER,
   submitted_forecasts::NUMBER,
   used_forecast_analytics::NUMBER,
   sent_emails_via_gong::NUMBER,
   called_with_gong_dialer::NUMBER,
   added_people_to_flows::NUMBER,
   completed_to_dos::NUMBER,
   user_id::VARCHAR,
   row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
   etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
 FROM source
 WHERE usage_date >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed