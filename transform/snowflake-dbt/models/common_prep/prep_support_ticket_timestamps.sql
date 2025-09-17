{{ simple_cte([
  ('field_events', 'prep_support_ticket_field_history'),
  ('ticket_comments', 'prep_support_ticket_comment'),
  ('user_source', 'zendesk_fivetran_user_source'),
  ('ticket_source', 'zendesk_fivetran_ticket_source'),
  ('satisfaction_ratings_source', 'zendesk_fivetran_satisfaction_rating_source')
]) }}, 

-- Get resolution timestamps from field events
resolution_timestamps AS (
  SELECT
    dim_support_ticket_id,
    MIN(CASE WHEN is_resolution_event = TRUE THEN updated_at END) AS first_solved_at,
    MAX(CASE WHEN is_resolution_event = TRUE THEN updated_at END) AS last_solved_at,
    -- Also get last closed timestamp for completeness
    MAX(CASE WHEN event_type = 'status_change' AND field_value = 'closed'
        THEN updated_at
    END)                                                   AS last_closed_at
  FROM field_events
  WHERE event_type = 'status_change'
  GROUP BY dim_support_ticket_id
),

-- Get assignment timestamps from field events  
assignment_timestamps AS (
  SELECT
    dim_support_ticket_id,
    MIN(CASE WHEN is_initial_assignment THEN updated_at END) AS initially_assigned_at,
    MAX(updated_at)                                          AS last_assigned_at,
    MAX(updated_at)                                          AS assignee_updated_at  -- Alias for backward compatibility
  FROM field_events
  WHERE event_type = 'assignment_change'
  GROUP BY dim_support_ticket_id
),

-- Enhanced first reply calculation using the existing comment logic
ticket_comments_with_roles AS (
  SELECT
    ticket_comments.dim_support_ticket_comment_id,
    ticket_comments.dim_support_ticket_id,
    ticket_source.created_at                      AS ticket_created_at,
    ticket_comments.created_at                    AS comment_created_at,
    ticket_comments.is_public,
    ticket_comments.comment_submission_channel,

    -- Agent classification logic 
    CASE
      -- All GitLab Support Organization users are considered agents
      WHEN user_source.organization_id = 28655938 THEN 'gitlab_agent'
      -- Ticket-specific roles (fallback for edge cases)
      WHEN ticket_comments.dim_support_user_id = ticket_source.assignee_id THEN 'assigned_agent'
      WHEN ticket_comments.dim_support_user_id = ticket_source.requester_id THEN 'customer'
      WHEN ticket_comments.dim_support_user_id = ticket_source.submitter_id THEN 'submitter'
      -- Filter out known automated/bot comments
      WHEN ticket_comments.comment_submission_channel = 'api' AND ticket_comments.dim_support_user_id IN (371478771020) THEN 'bot'
      WHEN ticket_comments.ticket_comment_body_text LIKE '%This organization has an Assigned Support Engineer%' THEN 'bot'
      WHEN ticket_comments.ticket_comment_body_text LIKE '%Organization Notes%' THEN 'bot'
      -- Fallback classification for other users
      WHEN ticket_comments.comment_submission_channel = 'web' AND ticket_comments.dim_support_user_id != ticket_source.requester_id THEN 'likely_agent'
      WHEN ticket_comments.comment_submission_channel = 'api' AND ticket_comments.dim_support_user_id != ticket_source.requester_id THEN 'likely_agent'
      ELSE 'other'
    END                                           AS commenter_type

  FROM ticket_comments
  INNER JOIN ticket_source ON ticket_comments.dim_support_ticket_id = ticket_source.ticket_id
  LEFT JOIN user_source ON ticket_comments.dim_support_user_id = user_source.user_id
  WHERE ticket_comments.is_public = TRUE  -- Only public comments count for first reply time
),

-- Filter for legitimate agent responses
filtered_agent_comments AS (
  SELECT *
  FROM ticket_comments_with_roles
  WHERE (
    commenter_type IN ('gitlab_agent', 'assigned_agent')
    -- Include likely agents who respond via 'web' channel
    OR (commenter_type = 'likely_agent' AND comment_submission_channel = 'web')
  )
  AND commenter_type != 'bot'  -- Exclude automated comments
  AND comment_created_at > ticket_created_at  -- Response must be after ticket creation
),

-- Calculate first reply timestamp
first_reply_timestamps AS (
  SELECT
    dim_support_ticket_id,
    MIN(comment_created_at) AS first_reply_at
  FROM filtered_agent_comments
  GROUP BY 1
),

-- Get latest comment timestamp for all tickets
latest_comment_timestamps AS (
  SELECT
    dim_support_ticket_id,
    MAX(created_at) AS latest_comment_added_at
  FROM ticket_comments
  WHERE is_public = TRUE
  GROUP BY 1
),

-- Get total agent replies count
total_replies AS (
  SELECT
    dim_support_ticket_id,
    COUNT(*)  AS total_replies
  FROM filtered_agent_comments
  GROUP BY 1
),

priority_at_first_reply AS (
  SELECT
    first_reply_timestamps.dim_support_ticket_id,
    ticket_source.ticket_priority AS ticket_priority_at_first_reply
  FROM first_reply_timestamps
  INNER JOIN ticket_source 
    ON first_reply_timestamps.dim_support_ticket_id = ticket_source.ticket_id
),

satisfaction_ratings AS (

  SELECT
    ticket_id  AS dim_support_ticket_id,
    satisfaction_score,
    created_at AS satisfaction_rating_created_at
  FROM satisfaction_ratings_source
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY ticket_id
    ORDER BY created_at DESC NULLS LAST
  ) = 1

),

final AS (
  SELECT
    ticket_source.ticket_id                AS dim_support_ticket_id,

    -- Core ticket timestamps
    ticket_source.created_at,
    ticket_source.updated_at,
    ticket_source.due_at,

    -- Resolution timestamps
    resolution_timestamps.first_solved_at,
    resolution_timestamps.last_solved_at,
    resolution_timestamps.last_closed_at,

    -- Assignment timestamps
    assignment_timestamps.initially_assigned_at,
    assignment_timestamps.last_assigned_at AS assigned_at,
    assignment_timestamps.assignee_updated_at,

    -- Reply timestamps
    first_reply_timestamps.first_reply_at,
    latest_comment_timestamps.latest_comment_added_at,

    -- Reply context
    total_replies.total_replies,
    priority_at_first_reply.ticket_priority_at_first_reply,

    -- Satisfaction ratings 
    satisfaction_ratings.satisfaction_score,
    satisfaction_ratings.satisfaction_rating_created_at

  FROM ticket_source
  LEFT JOIN resolution_timestamps
    ON ticket_source.ticket_id = resolution_timestamps.dim_support_ticket_id
  LEFT JOIN assignment_timestamps
    ON ticket_source.ticket_id = assignment_timestamps.dim_support_ticket_id
  LEFT JOIN first_reply_timestamps
    ON ticket_source.ticket_id = first_reply_timestamps.dim_support_ticket_id
  LEFT JOIN latest_comment_timestamps
    ON ticket_source.ticket_id = latest_comment_timestamps.dim_support_ticket_id
  LEFT JOIN total_replies
    ON ticket_source.ticket_id = total_replies.dim_support_ticket_id
  LEFT JOIN priority_at_first_reply
    ON ticket_source.ticket_id = priority_at_first_reply.dim_support_ticket_id
  LEFT JOIN satisfaction_ratings
    ON ticket_source.ticket_id = satisfaction_ratings.dim_support_ticket_id
)

SELECT *
FROM final
