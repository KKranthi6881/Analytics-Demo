{{ simple_cte([
    ('fct_support_ticket', 'fct_support_ticket'),
    ('dim_support_ticket', 'dim_support_ticket'),
    ('dim_support_user', 'dim_support_user'),
    ('dim_support_organization', 'dim_support_organization'),
    ('organization_tag_source', 'zendesk_fivetran_organization_tag_source'),
    ('user_tag_source', 'zendesk_fivetran_user_tag_source')

]) }},

-- Get organization tags
organization_tags AS (
  SELECT 
      organization_id,
      TO_JSON(ARRAY_AGG(tag_name) WITHIN GROUP 
        (ORDER BY tag_name))                    AS organization_tags
  FROM organization_tag_source
  GROUP BY organization_id
),

-- Get user tags for assignees and submitters
user_tags AS (
  SELECT 
      user_id,
      TO_JSON(ARRAY_AGG(tag_name) WITHIN GROUP 
        (ORDER BY tag_name))                    AS user_tags
  FROM user_tag_source
  GROUP BY user_id
),

-- Get assignee user info with organization region
assignee_users AS (
  SELECT 
      dim_support_user.dim_support_user_id,
      dim_support_organization.region AS assignee_region
  FROM dim_support_user 
  LEFT JOIN dim_support_organization 
      ON dim_support_user.dim_support_organization_id = dim_support_organization.dim_support_organization_id
),

-- Get submitter user info with organization region
submitter_users AS (
  SELECT 
      dim_support_user.dim_support_user_id,
      dim_support_organization.region AS submitter_region,
      dim_support_user.user_role                   AS submitter_role
  FROM dim_support_user 
  LEFT JOIN dim_support_organization 
      ON dim_support_user.dim_support_organization_id = dim_support_organization.dim_support_organization_id
),

final AS (
  SELECT 
    -- Primary identifiers
    fct_support_ticket.dim_support_ticket_id                    AS ticket_id,
    fct_support_ticket.dim_support_organization_id              AS organization_id,
    fct_support_ticket.assignee_id                              AS assignee_id,
    fct_support_ticket.brand_id                                 AS brand_id,
    fct_support_ticket.group_id                                 AS group_id,
    fct_support_ticket.requester_id                             AS requester_id,
    fct_support_ticket.submitter_id                             AS submitter_id,
    fct_support_ticket.dim_support_ticket_form_id               AS ticket_form_id,

    -- Ticket attributes (from dim_support_ticket and raw tables)
    dim_support_ticket.ticket_status                            AS ticket_status,
    dim_support_ticket.ticket_priority                          AS ticket_priority,

    -- All fields null in PROD for ticket_subject and this table 
    -- is exposed to Tableau so we don't want to show actual text here
    NULL                                                        AS ticket_subject, 
    MD5(dim_support_ticket.recipient_email)                     AS ticket_recipient,
    dim_support_ticket.ticket_url                               AS ticket_url,
    dim_support_ticket.ticket_tags                              AS ticket_tags,

    -- All fields null in PROD for ticket_description and this table 
    -- is exposed to Tableau so we don't want to show actual text here
    NULL                                                        AS ticket_description,
    dim_support_ticket.ticket_type                              AS ticket_type,

    -- Satisfaction rating
    fct_support_ticket.satisfaction_rating_id                   AS satisfaction_rating_id,
    COALESCE(fct_support_ticket.satisfaction_rating_score , 
      'unoffered')                                              AS satisfaction_rating_score,

    -- Channel and custom fields
    dim_support_ticket.submission_channel                       AS submission_channel,  
    NULL                                                        AS ticket_custom_field_values, -- not available with Fivetran

    -- Timestamps
    fct_support_ticket.updated_at::DATE                         AS date_updated,
    fct_support_ticket.created_at                               AS ticket_created_at,

    -- Custom GitLab fields 
    NULL                                                        AS ticket_lr_transaction_issue_type, -- not available with Fivetran
    fct_support_ticket.satisfaction_rating_created_at           AS satisfaction_rating_created_at,

    -- SLA and timing metrics
    fct_support_ticket.first_reply_time_minutes                 AS first_reply_time,
    dim_support_organization.salesforce_account_id              AS sfdc_account_id,
    COALESCE(dim_support_organization.sales_segmentation,
      'unknown')                                                AS organization_market_segment,
    organization_tags.organization_tags                         AS organization_tags,
    dim_support_ticket.ticket_priority_at_first_reply           AS ticket_priority_at_first_reply,
    dim_support_ticket.ticket_sla_policy_at_first_reply         AS ticket_sla_policy_at_first_reply,  
    (fct_support_ticket.first_reply_time_sla_target_hours/60)   AS first_reply_time_sla,
    fct_support_ticket.first_reply_at                           AS first_reply_at,
    fct_support_ticket.solved_at                                AS solved_at,
    (fct_support_ticket.first_reply_time_sla_target_hours/60)   AS policy_metrics_target,  
    fct_support_ticket.was_first_reply_sla_achieved             AS was_support_sla_met,

    -- For is_part_of_sla we used to evaluate zendesk_ticket_audit_first_comment 
    -- being public but this table is no longer available
    IFF(submitter_users.submitter_role = 'end_user', 
      TRUE, 
      FALSE)                                                      AS is_part_of_sla,  
    fct_support_ticket.was_first_reply_sla_achieved               AS was_sla_achieved,
    IFF(fct_support_ticket.was_first_reply_sla_achieved = FALSE, 
      TRUE, 
      FALSE)                                                      AS was_sla_breached,

    -- User regions and tags
    assignee_users.assignee_region                                AS assignee_region,
    assignee_tags.user_tags                                       AS assignee_tags,
    submitter_users.submitter_region                              AS submitter_region,  
    submitter_tags.user_tags                                      AS submitter_tags,
    dim_support_organization.region                               AS organization_region

  FROM fct_support_ticket 
  LEFT JOIN dim_support_ticket 
      ON fct_support_ticket.dim_support_ticket_id = dim_support_ticket.dim_support_ticket_id
  LEFT JOIN dim_support_organization 
      ON fct_support_ticket.dim_support_organization_id = dim_support_organization.dim_support_organization_id
  LEFT JOIN assignee_users
      ON fct_support_ticket.assignee_id = assignee_users.dim_support_user_id
  LEFT JOIN submitter_users
      ON fct_support_ticket.submitter_id = submitter_users.dim_support_user_id
  LEFT JOIN organization_tags
      ON fct_support_ticket.dim_support_organization_id = organization_tags.organization_id
  LEFT JOIN user_tags AS assignee_tags
      ON fct_support_ticket.assignee_id = assignee_tags.user_id
  LEFT JOIN user_tags AS submitter_tags 
      ON fct_support_ticket.submitter_id = submitter_tags.user_id
)

SELECT * 
FROM final