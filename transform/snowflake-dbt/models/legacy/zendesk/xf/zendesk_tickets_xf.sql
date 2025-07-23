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
        TO_JSON(ARRAY_AGG(tag_name) WITHIN GROUP (ORDER BY tag_name)) AS organization_tags
    FROM organization_tag_source
    GROUP BY organization_id
),

-- Get user tags for assignees and submitters
user_tags AS (
    SELECT 
        user_id,
        TO_JSON(ARRAY_AGG(tag_name) WITHIN GROUP (ORDER BY tag_name)) AS user_tags
    FROM user_tag_source
    GROUP BY user_id
),

-- Get assignee user info with organization region
assignee_users AS (
    SELECT 
        usr.dim_support_user_id,
        org.region AS assignee_region
    FROM dim_support_user usr
    LEFT JOIN dim_support_organization org
        ON usr.dim_support_organization_id = org.dim_support_organization_id
),

-- Get submitter user info with organization region
submitter_users AS (
    SELECT 
        usr.dim_support_user_id,
        org.region AS submitter_region,
        usr.user_role AS submitter_role
    FROM dim_support_user usr
    LEFT JOIN dim_support_organization org
        ON usr.dim_support_organization_id = org.dim_support_organization_id
),

final AS (
    SELECT 
        -- Primary identifiers
        fct.dim_support_ticket_id                AS ticket_id,
        fct.dim_support_organization_id          AS organization_id,
        fct.assignee_id                          AS assignee_id,
        fct.brand_id                             AS brand_id,
        fct.group_id                             AS group_id,
        fct.requester_id                         AS requester_id,
        fct.submitter_id                         AS submitter_id,
        fct.dim_support_ticket_form_id           AS ticket_form_id,

        -- Ticket attributes (from dim_support_ticket and raw tables)
        dim.ticket_status                        AS ticket_status,
        dim.ticket_priority                      AS ticket_priority,

        -- All fields null in PROD for ticket_subject and this table 
        -- is exposed to Tableau so we don't want to show actual text here
        NULL                                     AS ticket_subject, 
        MD5(dim.recipient_email)                 AS ticket_recipient,
        dim.ticket_url                           AS ticket_url,
        dim.ticket_tags                          AS ticket_tags,

          -- All fields null in PROD for ticket_description and this table 
          -- is exposed to Tableau so we don't want to show actual text here
        NULL                                     AS ticket_description,
        dim.ticket_type                          AS ticket_type,

        -- Satisfaction rating
        fct.satisfaction_rating_id               AS satisfaction_rating_id,
        fct.satisfaction_rating_score            AS satisfaction_rating_score,

        -- Channel and custom fields
        dim.submission_channel                   AS submission_channel,  
        NULL                                     AS ticket_custom_field_values, -- not available with Fivetran

        -- Timestamps
        fct.updated_at::DATE                     AS date_updated,
        fct.created_at                           AS ticket_created_at,

        -- Custom GitLab fields 
        NULL                                     AS ticket_lr_transaction_issue_type, -- not available with Fivetran
        fct.satisfaction_rating_created_at       AS satisfaction_rating_created_at,

        -- SLA and timing metrics
        fct.first_reply_time_minutes             AS first_reply_time,
        org.salesforce_account_id                AS sfdc_account_id,
        org.sales_segmentation                   AS organization_market_segment,
        organization_tags.organization_tags      AS organization_tags,
        dim.ticket_priority_at_first_reply       AS ticket_priority_at_first_reply,
        dim.ticket_sla_policy_at_first_reply     AS ticket_sla_policy_at_first_reply,  
        (fct.first_reply_time_sla_target_hours/60)  AS first_reply_time_sla,
        fct.first_reply_at                       AS first_reply_at,
        fct.solved_at                            AS solved_at,
        (fct.first_reply_time_sla_target_hours/60)  AS policy_metrics_target,  
        fct.was_first_reply_sla_achieved         AS was_support_sla_met,

        -- For is_part_of_sla we used to evaluate zendesk_ticket_audit_first_comment 
        -- being public but this table is no longer available
        IFF(submitter_users.submitter_role = 'end_user', 
          TRUE, 
          FALSE)                                  AS is_part_of_sla,  
        fct.was_first_reply_sla_achieved         AS was_sla_achieved,
        IFF(fct.was_first_reply_sla_achieved = FALSE, 
          TRUE, 
          FALSE)                                 AS was_sla_breached,

        -- User regions and tags
        assignee_users.assignee_region           AS assignee_region,
        assignee_tags.user_tags                  AS assignee_tags,
        submitter_users.submitter_region         AS submitter_region,  
        submitter_tags.user_tags                 AS submitter_tags,
        org.region                               AS organization_region

    FROM fct_support_ticket fct
    LEFT JOIN dim_support_ticket dim
        ON fct.dim_support_ticket_id = dim.dim_support_ticket_id
    LEFT JOIN dim_support_organization org
        ON fct.dim_support_organization_id = org.dim_support_organization_id
    LEFT JOIN assignee_users
        ON fct.assignee_id = assignee_users.dim_support_user_id
    LEFT JOIN submitter_users
        ON fct.submitter_id = submitter_users.dim_support_user_id
    LEFT JOIN organization_tags
        ON fct.dim_support_organization_id = organization_tags.organization_id
    LEFT JOIN user_tags AS assignee_tags
        ON fct.assignee_id = assignee_tags.user_id
    LEFT JOIN user_tags AS submitter_tags 
        ON fct.submitter_id = submitter_tags.user_id
)

SELECT * 
FROM final