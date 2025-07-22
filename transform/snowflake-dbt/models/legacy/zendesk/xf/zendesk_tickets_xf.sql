{# WITH zendesk_tickets AS (

    SELECT {{ dbt_utils.star(from=ref('zendesk_tickets_source')) }}
    FROM {{ref('zendesk_tickets_source')}}

), zendesk_users_source AS (

    SELECT *
    FROM {{ref('zendesk_users_source')}}

), zendesk_ticket_metrics AS (

    SELECT
      ticket_id,
      solved_at,
      LEAST(sla_reply_time_business_hours, sla_reply_time_calendar_hours) AS first_reply_time
    FROM {{ref('zendesk_ticket_metrics')}}

), zendesk_sla_policies AS (

    SELECT DISTINCT 
      zendesk_sla_policy_id,
      zendesk_sla_title,
      policy_metrics_business_hours,
      policy_metrics_priority,
      policy_metrics_target
    FROM {{ref('zendesk_sla_policies_source')}}
    WHERE policy_metrics_metric = 'first_reply_time'

), zendesk_organizations AS (

    SELECT 
      organization_id,
      sfdc_account_id,
      organization_tags,
      organization_market_segment,
      organization_region
    FROM {{ref('zendesk_organizations_source')}}

), zendesk_tickets_sla AS (

    SELECT *
    FROM {{ref('zendesk_tickets_sla_xf')}}

), zendesk_satisfaction_ratings AS (

    SELECT *
    FROM {{ref('zendesk_satisfaction_ratings_source')}}

), zendesk_ticket_custom_field_values_sensitive AS (
  
    SELECT *
    FROM {{ref('zendesk_ticket_custom_field_values_sensitive')}}
  
), zendesk_ticket_custom_fields AS (
  
    SELECT *
    FROM {{ref('zendesk_ticket_custom_fields')}}
  
), zendesk_ticket_forms AS (
  
    SELECT *
    FROM {{ref('zendesk_ticket_forms_source')}}
    
), zendesk_ticket_audit_first_comment AS (

    SELECT
      ticket_id,
      audit_created_at                          AS sla_audit_created_at,
      IFF(audit_value = '0', FALSE, TRUE)       AS is_first_comment_public

    FROM {{ref('zendesk_ticket_audits')}}
    WHERE audit_field = 'is_public'
    QUALIFY ROW_NUMBER() OVER(PARTITION BY ticket_id ORDER BY sla_audit_created_at) = 1

), zendesk_ticket_lr_transaction_issue_type AS (

    SELECT
      zendesk_ticket_custom_field_values_sensitive.ticket_id,
      zendesk_ticket_custom_fields.ticket_field_name
    FROM zendesk_ticket_custom_field_values_sensitive
    INNER JOIN zendesk_ticket_custom_fields
      ON zendesk_ticket_custom_fields.ticket_field_value = zendesk_ticket_custom_field_values_sensitive.ticket_custom_field_value
    INNER JOIN zendesk_tickets
      ON zendesk_ticket_custom_field_values_sensitive.ticket_id = zendesk_tickets.ticket_id
    WHERE zendesk_ticket_custom_fields.ticket_field_id = '360020421853'  -- Transaction issue type custom field id
      AND zendesk_tickets.ticket_form_id IN (
        SELECT DISTINCT ticket_form_id 
        FROM zendesk_ticket_forms
        WHERE display_name = 'Licensing and renewals problems' -- Licensing and Renewal Form
    ) 

)

SELECT DISTINCT 
  zendesk_tickets.*,
  zendesk_ticket_lr_transaction_issue_type.ticket_field_name  AS ticket_lr_transaction_issue_type,
  zendesk_satisfaction_ratings.created_at                     AS satisfaction_rating_created_at,
  zendesk_ticket_metrics.first_reply_time,
  zendesk_organizations.sfdc_account_id,
  zendesk_organizations.organization_market_segment,
  zendesk_organizations.organization_tags,
  zendesk_tickets_sla.priority                                AS ticket_priority_at_first_reply,
  zendesk_tickets_sla.sla_policy                              AS ticket_sla_policy_at_first_reply,
  zendesk_tickets_sla.first_reply_time_sla,
  zendesk_tickets_sla.first_reply_at,
  zendesk_ticket_metrics.solved_at,
  zendesk_sla_policies.policy_metrics_target,
  IFF(zendesk_tickets_sla.first_reply_time_sla <= zendesk_sla_policies.policy_metrics_target, 
      True, False)                                            AS was_support_sla_met,
  IFF(zendesk_users_submitter.role = 'end-user'
    OR (
        zendesk_users_submitter.role IN ('agent', 'admin')
        AND zendesk_ticket_audit_first_comment.is_first_comment_public = FALSE
        ),
      TRUE, FALSE
    )                                                         AS is_part_of_sla,
  IFF(zendesk_tickets_sla.first_reply_time_sla <= zendesk_sla_policies.policy_metrics_target, 
      True, False)                                            AS was_sla_achieved,
  IFF(zendesk_tickets_sla.first_reply_time_sla > zendesk_sla_policies.policy_metrics_target,
      True, False)                                            AS was_sla_breached,
  zendesk_agent.user_region                                 AS assignee_region,
  zendesk_agent.tags                                            AS assignee_tags,
  zendesk_users_submitter.user_region                         AS submitter_region,
  zendesk_users_submitter.tags                         AS submitter_tags,
  zendesk_organizations.organization_region                   AS organization_region

FROM zendesk_tickets
LEFT JOIN zendesk_ticket_metrics
  ON zendesk_tickets.ticket_id = zendesk_ticket_metrics.ticket_id
LEFT JOIN zendesk_organizations
  ON zendesk_tickets.organization_id = zendesk_organizations.organization_id
LEFT JOIN zendesk_tickets_sla
  ON zendesk_tickets.ticket_id = zendesk_tickets_sla.ticket_id
LEFT JOIN zendesk_sla_policies
  ON zendesk_tickets_sla.priority = zendesk_sla_policies.policy_metrics_priority
  AND zendesk_tickets_sla.sla_policy = zendesk_sla_policies.zendesk_sla_title
LEFT JOIN zendesk_users_source AS zendesk_agent
  ON zendesk_agent.user_id = zendesk_tickets.assignee_id
LEFT JOIN zendesk_users_source AS zendesk_users_submitter
  ON zendesk_users_submitter.user_id = zendesk_tickets.submitter_id
LEFT JOIN zendesk_satisfaction_ratings
  ON zendesk_satisfaction_ratings.satisfaction_rating_id = zendesk_tickets.satisfaction_rating_id
LEFT JOIN zendesk_ticket_audit_first_comment
  ON zendesk_ticket_audit_first_comment.ticket_id = zendesk_tickets.ticket_id
LEFT JOIN zendesk_ticket_lr_transaction_issue_type
  ON zendesk_ticket_lr_transaction_issue_type.ticket_id = zendesk_tickets.ticket_id #}


{{ simple_cte([
    ('fct_support_ticket', 'fct_support_ticket'),
    ('dim_support_ticket', 'dim_support_ticket'),
    ('dim_support_user', 'dim_support_user'),
    ('dim_support_organization', 'dim_support_organization')

]) }},

    {# ('raw_organization_tag', 'RAW.ZENDESK_FIVETRAN.ORGANIZATION_TAG'),
    ('raw_user_tag', 'RAW.ZENDESK_FIVETRAN.USER_TAG') #}

-- Get organization tags
{# organization_tags AS (
    SELECT 
        organization_id,
        LISTAGG(tag, ', ') WITHIN GROUP (ORDER BY tag) AS organization_tags
    FROM raw_organization_tag
    GROUP BY organization_id
), #}

-- Get user tags for assignees and submitters
{# user_tags AS (
    SELECT 
        user_id,
        LISTAGG(tag, ', ') WITHIN GROUP (ORDER BY tag) AS user_tags
    FROM raw_user_tag
    GROUP BY user_id
), #}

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
        org.region AS submitter_region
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
        NULL                                     AS ticket_subject,
        dim.recipient_email                      AS ticket_recipient,
        dim.ticket_url                           AS ticket_url,
        dim.ticket_tags                          AS ticket_tags,
        NULL                                     AS ticket_description,
        dim.ticket_type                          AS ticket_type,

        -- Satisfaction rating
        fct.satisfaction_rating_id               AS satisfaction_rating_id,
        fct.satisfaction_rating_score            AS satisfaction_rating_score,

        -- Channel and custom fields
        dim.submission_channel                   AS submission_channel,  
        NULL                                     AS ticket_custom_field_values,

        -- Timestamps
        fct.updated_at                           AS date_updated,
        fct.created_at                           AS ticket_created_at,

        -- Custom GitLab fields 
        NULL                                     AS ticket_lr_transaction_issue_type,
        fct.satisfaction_rating_created_at       AS satisfaction_rating_created_at,

        -- SLA and timing metrics
        fct.first_reply_time_minutes             AS first_reply_time,
        org.salesforce_account_id                AS sfdc_account_id,
        org.sales_segmentation                   AS organization_market_segment,
        {# organization_tags.organization_tags      AS organization_tags, #}
        dim.ticket_priority_at_first_reply       AS ticket_priority_at_first_reply,
        -- sla_policies.sla_policy_title            AS ticket_sla_policy_at_first_reply,  -- TO BE ADDED IN FUTURE
        fct.first_reply_time_sla_hours           AS first_reply_time_sla,
        fct.first_reply_at                       AS first_reply_at,
        fct.solved_at                            AS solved_at,
        -- sla_policies.policy_metrics_target       AS policy_metrics_target,  -- TO BE ADDED IN FUTURE
        fct.was_first_reply_sla_achieved         AS was_support_sla_met,
        -- NULL                                     AS is_part_of_sla,  -- TO BE ADDED IN FUTURE
        fct.was_first_reply_sla_achieved         AS was_sla_achieved,
        IFF(fct.was_first_reply_sla_achieved = FALSE, 
          TRUE, 
          FALSE)                                 AS was_sla_breached,

        -- User regions and tags
        assignee_users.assignee_region           AS assignee_region,
        {# assignee_tags.user_tags                  AS assignee_tags, #}
        submitter_users.submitter_region         AS submitter_region,  
        {# submitter_tags.user_tags                 AS submitter_tags, #}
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
    {# LEFT JOIN organization_tags
        ON fct.dim_support_organization_id = organization_tags.organization_id
    LEFT JOIN user_tags assignee_tags
        ON fct.assignee_id = assignee_tags.user_id #}
    {# LEFT JOIN user_tags submitter_tags #}
        {# ON fct.submitter_id = submitter_tags.user_id #}
)

SELECT * 
FROM final