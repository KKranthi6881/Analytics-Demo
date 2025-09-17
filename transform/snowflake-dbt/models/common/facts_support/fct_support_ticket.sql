{{ simple_cte([
    ('ticket_source', 'zendesk_fivetran_ticket_source'),
    ('prep_timestamps', 'prep_support_ticket_timestamps'),
    ('prep_durations', 'prep_support_ticket_durations'),
    ('prep_sla', 'prep_support_ticket_sla'),
    ('prep_tags_flags', 'prep_support_ticket_tags_and_flags')
]) }},

final AS (

  SELECT
    -- Primary identifiers
    {{ dbt_utils.generate_surrogate_key([
      'ticket_source.ticket_id', 
      'ticket_source.updated_at'
    ]) }} AS fct_support_ticket_sk,
    ticket_source.ticket_id                         AS dim_support_ticket_id,

    -- Foreign keys from ticket_source
    ticket_source.assignee_id,
    ticket_source.brand_id,
    ticket_source.forum_topic_id,
    ticket_source.organization_id                   AS dim_support_organization_id,
    ticket_source.requester_id,
    ticket_source.submitter_id,
    ticket_source.group_id,
    ticket_source.external_id,
    ticket_source.custom_status_id,
    ticket_source.problem_id,
    ticket_source.ticket_form_id                    AS dim_support_ticket_form_id,
    ticket_source.merged_ticket_ids,
    ticket_source.followup_ids,
    prep_tags_flags.satisfaction_rating_id,

    -- Timestamps from prep_timestamps
    prep_timestamps.created_at,
    prep_timestamps.updated_at,
    prep_timestamps.due_at,
    prep_timestamps.first_solved_at,
    prep_timestamps.first_solved_at                 AS solved_at, -- retaining for backward compatibility with dependencies
    prep_timestamps.last_solved_at, 
    prep_timestamps.first_reply_at,
    prep_tags_flags.satisfaction_rating_created_at,
    prep_timestamps.initially_assigned_at,
    prep_timestamps.last_assigned_at,
    prep_timestamps.latest_comment_added_at,
    prep_timestamps.assignee_updated_at,

    -- Flags 
    ticket_source.is_public,
    ticket_source.is_assignee_ooo,
    prep_tags_flags.is_duplicate,
    prep_tags_flags.is_follow_up,
    prep_tags_flags.is_2fa,
    prep_tags_flags.is_engineering_involved,
    prep_tags_flags.is_closed,
    prep_tags_flags.is_reduced_effort,
    prep_tags_flags.has_plan,
    prep_sla.was_first_reply_sla_achieved,

    -- Resolution information 
    prep_durations.time_to_first_resolution_minutes,
    prep_durations.time_to_last_resolution_minutes,
    prep_durations.time_to_first_resolution_minutes_business_hours,
    prep_durations.time_to_last_resolution_minutes_business_hours,

    -- First Reply Time 
    prep_durations.first_reply_time_minutes,
    prep_durations.first_reply_time_hours,
    prep_durations.first_reply_time_minutes_business_hours,
    prep_sla.first_reply_time_sla_target_hours,

    -- Wait times 
    prep_durations.requester_wait_time_minutes,
    prep_durations.requester_wait_time_hours,
    prep_durations.requester_wait_time_minutes_business_hours,
    prep_durations.customer_wait_time_minutes,
    prep_durations.customer_wait_time_hours,
    prep_durations.customer_wait_time_ratio_first_resolution,
    prep_durations.customer_wait_time_ratio_last_resolution,
    prep_durations.agent_wait_time_minutes,
    prep_durations.agent_wait_time_hours,
    prep_durations.agent_wait_time_minutes_business_hours,
    prep_durations.on_hold_time_minutes,
    prep_durations.on_hold_time_minutes_business_hours,

    -- Operational metrics 
    prep_durations.reopens,
    prep_durations.assignee_station_number,
    prep_durations.group_station_number,

    -- Additional metrics 
    prep_timestamps.total_replies,

    -- Satisfaction rating 
    prep_tags_flags.satisfaction_score              AS satisfaction_rating_score

  FROM ticket_source
  LEFT JOIN prep_timestamps
    ON ticket_source.ticket_id = prep_timestamps.dim_support_ticket_id
  LEFT JOIN prep_durations
    ON ticket_source.ticket_id = prep_durations.dim_support_ticket_id
  LEFT JOIN prep_sla
    ON ticket_source.ticket_id = prep_sla.dim_support_ticket_id
  LEFT JOIN prep_tags_flags
    ON ticket_source.ticket_id = prep_tags_flags.dim_support_ticket_id

)

SELECT *
FROM final
