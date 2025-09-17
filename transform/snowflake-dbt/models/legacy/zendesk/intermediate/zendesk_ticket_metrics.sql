{{ config({
    "schema": "legacy"
  })
}}

WITH source AS (

  SELECT *
  FROM {{ ref('fct_support_ticket') }}

),

final AS (

  SELECT
    -- IDs
    dim_support_ticket_id::NUMBER                                    AS ticket_metrics_id,
    dim_support_ticket_id::NUMBER                                    AS ticket_id,

    -- Agent wait times
    ROUND(agent_wait_time_minutes_business_hours, 0)::FLOAT          AS agent_wait_time_in_minutes_business_hours,
    ROUND(agent_wait_time_minutes, 0)::FLOAT                         AS agent_wait_time_in_minutes_calendar_hours,

    -- Resolution times
    ROUND(time_to_first_resolution_minutes_business_hours, 0)::FLOAT AS first_resolution_time_in_minutes_during_business_hours,
    ROUND(time_to_first_resolution_minutes, 0)::FLOAT                AS first_resolution_time_in_minutes_during_calendar_hours,
    ROUND(time_to_last_resolution_minutes_business_hours, 0)::FLOAT  AS full_resolution_time_in_minutes_during_business_hours,
    ROUND(time_to_last_resolution_minutes, 0)::FLOAT                 AS full_resolution_time_in_minutes_during_calendar_hours,

    -- Other timing metrics
    ROUND(on_hold_time_minutes_business_hours, 0)::FLOAT             AS on_hold_time_in_minutes_during_business_hours,
    ROUND(on_hold_time_minutes, 0)::FLOAT                            AS on_hold_time_in_minutes_during_calendar_hours,
    reopens::NUMBER                                                  AS reopens,
    total_replies::NUMBER                                            AS total_replies,

    -- Reply times
    ROUND(first_reply_time_minutes_business_hours, 0)::FLOAT         AS reply_time_in_minutes_during_business_hours,
    ROUND(first_reply_time_minutes, 0)::FLOAT                        AS reply_time_in_minutes_during_calendar_hours,

    -- Wait times
    ROUND(requester_wait_time_minutes_business_hours, 0)::FLOAT      AS requester_wait_time_in_minutes_during_business_hours,
    ROUND(requester_wait_time_minutes, 0)::FLOAT                     AS requester_wait_time_in_minutes_during_calendar_hours,

    -- Station numbers
    assignee_station_number::NUMBER                                  AS assignee_station_number,
    group_station_number::NUMBER                                     AS group_station_number,

    -- Timestamps
    created_at::TIMESTAMP_NTZ                                        AS created_at,
    last_assigned_at::TIMESTAMP_NTZ                                  AS assigned_at,
    initially_assigned_at::TIMESTAMP_NTZ                             AS initially_assigned_at,
    latest_comment_added_at::TIMESTAMP_NTZ                           AS latest_comment_added_at,
    solved_at::TIMESTAMP_NTZ                                         AS solved_at,
    updated_at::TIMESTAMP_NTZ                                        AS updated_at,
    assignee_updated_at::TIMESTAMP_NTZ                               AS assignee_updated_at,

    -- SLA reply times
    LEAST_IGNORE_NULLS(
      first_resolution_time_in_minutes_during_calendar_hours,
      full_resolution_time_in_minutes_during_calendar_hours,
      reply_time_in_minutes_during_calendar_hours
    )::FLOAT                                                         AS sla_reply_time_calendar_hours,

    LEAST_IGNORE_NULLS(
      first_resolution_time_in_minutes_during_business_hours,
      full_resolution_time_in_minutes_during_business_hours,
      reply_time_in_minutes_during_business_hours
    )::FLOAT                                                         AS sla_reply_time_business_hours

  FROM source

)

SELECT *
FROM final
