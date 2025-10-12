WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','gong_usage') }}
),

renamed AS (
  SELECT
    user_name::STRING                               AS user_name,
    usage_date::DATE                                AS usage_date,
    recorded_calls::NUMBER                          AS recorded_calls,
    calls_listened_to::NUMBER                       AS calls_listened_to,
    minutes_listened_to_calls::FLOAT                AS minutes_listened_to_calls,
    reviewed_calls::NUMBER                          AS reviewed_calls,
    shared_calls::NUMBER                            AS shared_calls,
    viewed_call_spotlight::NUMBER                   AS viewed_call_spotlight,
    interacted_with_call_spotlight::NUMBER          AS interacted_with_call_spotlight,
    commented_on_calls::NUMBER                      AS commented_on_calls,
    asked_anything_about_a_call::NUMBER             AS asked_anything_about_a_call,
    call_scorecards_given::NUMBER                   AS call_scorecards_given,
    reviewed_pipeline::NUMBER                       AS reviewed_pipeline,
    conducted_follow_up_steps::NUMBER               AS conducted_follow_up_steps,
    inspected_deals::NUMBER                         AS inspected_deals,
    reviewed_deal_analytics::NUMBER                 AS reviewed_deal_analytics,
    asked_anything_about_a_deal_or_account::NUMBER  AS asked_anything_about_a_deal_or_account,
    viewed_analytic_reports::NUMBER                 AS viewed_analytic_reports,
    viewed_initiative_boards::NUMBER                AS viewed_initiative_boards,
    reviewed_forecast::NUMBER                       AS reviewed_forecast,
    submitted_forecasts::NUMBER                     AS submitted_forecasts,
    used_forecast_analytics::NUMBER                 AS used_forecast_analytics,
    sent_emails_via_gong::NUMBER                    AS sent_emails_via_gong,
    called_with_gong_dialer::NUMBER                 AS called_with_gong_dialer,
    added_people_to_flows::NUMBER                   AS added_people_to_flows,
    completed_to_dos::NUMBER                        AS completed_to_dos,
    user_id::STRING                                 AS user_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed