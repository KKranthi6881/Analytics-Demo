{{ config(
    materialized="table",
    tags=["product", "mnpi_exception"]
) }}

WITH code_suggestion_events AS (
  SELECT DISTINCT
    behavior_structured_event_pk,
    behavior_at,
    behavior_at::DATE AS behavior_date,
    event_action
  FROM {{ ref('mart_behavior_structured_event_ai_gateway_flattened') }}
  WHERE feature_category = 'code_suggestions' 
    AND app_id = 'gitlab_ai_gateway'
),

events_per_second_all AS (
  SELECT
    behavior_date,
    DATE_TRUNC('second', behavior_at) AS event_second,
    COUNT(*) AS events_per_second  -- Simplified from COUNT(DISTINCT)
  FROM code_suggestion_events
  GROUP BY 1, 2
),

daily_peak_events_all AS (
  SELECT
    behavior_date,
    MAX(events_per_second) AS peak_events_per_second
  FROM events_per_second_all
  GROUP BY 1
),

events_per_second_by_action AS (
  SELECT
    behavior_date,
    event_action,
    DATE_TRUNC('second', behavior_at) AS event_second,
    COUNT(*) AS events_per_second  -- Simplified from COUNT(DISTINCT)
  FROM code_suggestion_events
  WHERE event_action IN ('request_generate_code', 'request_complete_code', 'request_code_suggestions')
  GROUP BY 1, 2, 3
),

daily_peak_events_by_action AS (
  SELECT
    behavior_date,
    event_action,
    MAX(events_per_second) AS peak_events_per_second
  FROM events_per_second_by_action
  GROUP BY 1, 2
),

peak_generate_code_events AS (
  SELECT
    behavior_date,
    peak_events_per_second AS peak_generate_code_events_per_second
  FROM daily_peak_events_by_action
  WHERE event_action = 'request_generate_code'
),

peak_complete_code_events AS (
  SELECT
    behavior_date,
    peak_events_per_second AS peak_complete_code_events_per_second
  FROM daily_peak_events_by_action
  WHERE event_action = 'request_complete_code'
),

peak_code_suggestions_events AS (
  SELECT
    behavior_date,
    peak_events_per_second AS peak_code_suggestions_events_per_second
  FROM daily_peak_events_by_action
  WHERE event_action = 'request_code_suggestions'
),

daily_events_all AS (
  SELECT
    behavior_date,
    COUNT(*) AS total_events  -- Simplified from COUNT(DISTINCT)
  FROM code_suggestion_events
  GROUP BY 1
),

daily_events_by_action AS (
  SELECT
    behavior_date,
    event_action,
    COUNT(*) AS action_events  -- Simplified from COUNT(DISTINCT)
  FROM code_suggestion_events
  WHERE event_action IN ('request_generate_code', 'request_complete_code', 'request_code_suggestions')
  GROUP BY 1, 2
),

request_generate_code_metrics AS (
  SELECT
    behavior_date,
    action_events AS request_generate_code_events
  FROM daily_events_by_action
  WHERE event_action = 'request_generate_code'
),

request_complete_code_metrics AS (
  SELECT
    behavior_date,
    action_events AS request_complete_code_events
  FROM daily_events_by_action
  WHERE event_action = 'request_complete_code'
),

request_code_suggestions_metrics AS (
  SELECT
    behavior_date,
    action_events AS request_code_suggestions_events
  FROM daily_events_by_action
  WHERE event_action = 'request_code_suggestions'
)

SELECT
  daily_events_all.behavior_date,
  daily_events_all.total_events,
  daily_peak_events_all.peak_events_per_second,
  COALESCE(request_generate_code_metrics.request_generate_code_events, 0) AS request_generate_code_events,
  COALESCE(request_complete_code_metrics.request_complete_code_events, 0) AS request_complete_code_events,
  COALESCE(request_code_suggestions_metrics.request_code_suggestions_events, 0) AS request_code_suggestions_events,
  COALESCE(peak_generate_code_events.peak_generate_code_events_per_second, 0) AS peak_generate_code_events_per_second,
  COALESCE(peak_complete_code_events.peak_complete_code_events_per_second, 0) AS peak_complete_code_events_per_second,
  COALESCE(peak_code_suggestions_events.peak_code_suggestions_events_per_second, 0) AS peak_code_suggestions_events_per_second
FROM daily_events_all
LEFT JOIN daily_peak_events_all
  ON daily_events_all.behavior_date = daily_peak_events_all.behavior_date
LEFT JOIN request_generate_code_metrics
  ON daily_events_all.behavior_date = request_generate_code_metrics.behavior_date
LEFT JOIN request_complete_code_metrics
  ON daily_events_all.behavior_date = request_complete_code_metrics.behavior_date
LEFT JOIN request_code_suggestions_metrics
  ON daily_events_all.behavior_date = request_code_suggestions_metrics.behavior_date
LEFT JOIN peak_generate_code_events
  ON daily_events_all.behavior_date = peak_generate_code_events.behavior_date
LEFT JOIN peak_complete_code_events
  ON daily_events_all.behavior_date = peak_complete_code_events.behavior_date
LEFT JOIN peak_code_suggestions_events
  ON daily_events_all.behavior_date = peak_code_suggestions_events.behavior_date