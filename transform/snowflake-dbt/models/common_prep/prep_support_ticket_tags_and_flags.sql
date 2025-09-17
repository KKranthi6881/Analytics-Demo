{{ simple_cte([
  ('ticket_source', 'zendesk_fivetran_ticket_source'),
  ('ticket_tags_source', 'zendesk_fivetran_ticket_tag_source'),
  ('satisfaction_ratings_source', 'zendesk_fivetran_satisfaction_rating_source')
]) }}, 

ticket_tags AS (

  SELECT
    ticket_id           AS dim_support_ticket_id,
    -- Create a list of the tags associated with a given ticket
    COALESCE(
      LISTAGG(LOWER(tag_name), ', ')
      WITHIN GROUP (ORDER BY tag_name),
      ''
    )                   AS ticket_tags,
    -- Also create array for precise tag matching
    ARRAY_AGG(tag_name) AS ticket_tags_array
  FROM ticket_tags_source
  GROUP BY 1

),

satisfaction_ratings AS (

  SELECT
    ticket_id  AS dim_support_ticket_id,
    satisfaction_rating_id,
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
    ticket_source.ticket_id                                               AS dim_support_ticket_id,
    satisfaction_ratings.satisfaction_rating_id,
    ticket_source.created_at,
    ticket_tags.ticket_tags,
    ticket_tags.ticket_tags_array,

    -- Columns for downstream filtering with enhanced reduced effort logic
    IFF(
      ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['closed_by_merge'::VARIANT]),
      TRUE, FALSE
    )                                                                     AS is_duplicate,

    IFF(
      ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['followup_ticket'::VARIANT]),
      TRUE, FALSE
    )                                                                     AS is_follow_up,

    IFF(CONTAINS(ticket_tags.ticket_tags, 'autoresponder_'), TRUE, FALSE) AS is_2fa,

    IFF(
      CONTAINS(ticket_tags.ticket_tags, 'gitlab_issue_link')
      OR CONTAINS(ticket_tags.ticket_tags, 'gitlab_merge_request_link'),
      TRUE,
      FALSE
    )                                                                     AS is_engineering_involved,

    -- Enhanced reduced effort classification using precise array matching
    IFF(ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, [
      'autoclose-2fa-free'::VARIANT,
      'autoresponder_free_tickets'::VARIANT,
      'auto_reply_free_plan'::VARIANT,
      'agent_identified_free_user'::VARIANT,
      'autowork_account_blocked'::VARIANT,
      'autowork_no_confirmation_email'::VARIANT,
      'autowork_forgot_password'::VARIANT,
      'autoreply_saas_free'::VARIANT,
      'autoreply_prospect_free'::VARIANT,
      'close_unmonitored_inbox'::VARIANT,
      'autoclose_namesquatting_free'::VARIANT,
      'autoclose_security'::VARIANT,
      'autoresponder_gdpr'::VARIANT,
      'autoclose_sm_free'::VARIANT,
      'closed_unassociated_ticket'::VARIANT,
      'saas_account_access_issues_locked'::VARIANT,
      'submitted_via_gitlab_email'::VARIANT,
      'autoclose_nonapproved_users'::VARIANT
    ])
    OR (
      ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['email_suppression_autochecked'::VARIANT])
      AND ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['free_customer'::VARIANT])
    )
    OR (
      ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['verification_requested'::VARIANT])
      AND ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, ['stage-needsorg'::VARIANT])
    ),
    TRUE,
    FALSE)                                                                AS is_reduced_effort,

    -- Plan classification using precise array matching
    IFF(ARRAYS_OVERLAP(ticket_tags.ticket_tags_array, [
      'starter'::VARIANT, 'premium'::VARIANT, 'ultimate'::VARIANT,
      'gold'::VARIANT, 'silver'::VARIANT, 'bronze'::VARIANT, 'basic'::VARIANT
    ]),
    TRUE,
    FALSE)                                                                AS has_plan,

    IFF(ticket_status IN ('closed', 'solved'), TRUE, FALSE)               AS is_closed,

    -- Satisfaction ratings 
    satisfaction_ratings.satisfaction_score,
    satisfaction_ratings.satisfaction_rating_created_at

  FROM ticket_source
  LEFT JOIN ticket_tags
    ON ticket_source.ticket_id = ticket_tags.dim_support_ticket_id
  LEFT JOIN satisfaction_ratings
    ON ticket_source.ticket_id = satisfaction_ratings.dim_support_ticket_id
)

SELECT *
FROM final
