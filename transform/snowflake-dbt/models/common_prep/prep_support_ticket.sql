{{ simple_cte([
    ('ticket_source', 'zendesk_fivetran_ticket_source'),
    ('ticket_tags_source', 'zendesk_fivetran_ticket_tag_source'),
    ('ticket_field_history', 'prep_support_ticket_field_history'),
    ('ticket_comments', 'prep_support_ticket_comment'),
    ('user_source', 'zendesk_fivetran_user_source'),
]) }},

ticket_tags AS (
    SELECT 
        ticket_id AS dim_support_ticket_id,
        -- Create a list of the tags associated with a given ticket
        COALESCE(
            LISTAGG(lower(tag_name), ', ') WITHIN GROUP (ORDER BY tag_name), 
            ''
        ) AS ticket_tags
    FROM ticket_tags_source
    GROUP BY 1
),

solved_tickets AS (
    SELECT 
        dim_support_ticket_id,
        MIN(updated_at) AS solved_at
    FROM ticket_field_history
    WHERE field_name = 'status' 
        AND field_value = 'solved'
    GROUP BY 1
),

-- Improved First Reply Time Calculation
ticket_comments_with_roles AS (
    SELECT 
        ticket_comments.dim_support_ticket_comment_id AS comment_id,
        ticket_comments.dim_support_ticket_id AS ticket_id,
        ticket_comments.dim_support_user_id AS comment_user_id,
        ticket_comments.created_at AS comment_created_at,
        ticket_comments.is_public AS is_public,
        ticket_comments.via_channel,
        ticket_comments.ticket_comment_body_text,
        ticket_source.created_at AS ticket_created_at,
        ticket_source.assignee_id,
        ticket_source.requester_id,
        ticket_source.submitter_id,
        user_source.organization_id AS comment_user_org_id,
        user_source.custom_role_id AS comment_user_role_id,
        user_source.default_group_id AS comment_user_group_id,
        
        -- Improved agent classification logic
        CASE 
            -- All GitLab Support Organization users are considered agents
            -- This includes all known support roles: 1288263, 8869919308956, 360004957599, 360001716320
            WHEN user_source.organization_id = 28655938 THEN 'gitlab_agent'
            
            -- Ticket-specific roles (fallback for edge cases)
            WHEN ticket_comments.dim_support_user_id = ticket_source.assignee_id THEN 'assigned_agent'
            WHEN ticket_comments.dim_support_user_id = ticket_source.requester_id THEN 'customer'  
            WHEN ticket_comments.dim_support_user_id = ticket_source.submitter_id THEN 'submitter'
            
            -- Filter out known automated/bot comments
            WHEN ticket_comments.via_channel = 'api' AND ticket_comments.dim_support_user_id IN (371478771020) THEN 'bot' -- Known automation user
            WHEN ticket_comments.ticket_comment_body_text LIKE '%This organization has an Assigned Support Engineer%' THEN 'bot'
            WHEN ticket_comments.ticket_comment_body_text LIKE '%Organization Notes%' THEN 'bot'
            WHEN ticket_comments.ticket_comment_body_text LIKE '%## This organization has%' THEN 'bot'
            
            -- Fallback classification for other users
            WHEN ticket_comments.via_channel = 'web' AND ticket_comments.dim_support_user_id != ticket_source.requester_id THEN 'likely_agent'
            WHEN ticket_comments.via_channel = 'api' AND ticket_comments.dim_support_user_id != ticket_source.requester_id THEN 'likely_agent'
            
            ELSE 'other'
        END AS commenter_type
        
    FROM ticket_comments
    INNER JOIN ticket_source ON ticket_comments.dim_support_ticket_id = ticket_source.ticket_id
    LEFT JOIN user_source ON ticket_comments.dim_support_user_id = user_source.user_id
    WHERE ticket_comments.is_public = TRUE  -- Only public comments count for FRT
),

-- Filter for legitimate agent responses for first reply time calculation
filtered_agent_comments AS (
    SELECT *
    FROM ticket_comments_with_roles 
    WHERE commenter_type IN ('gitlab_agent', 'assigned_agent')  -- Include all potential agents
        AND commenter_type != 'bot'  -- Exclude automated comments
        AND comment_created_at > ticket_created_at  -- Response must be after ticket creation
),

-- Calculate first reply time based on first legitimate agent response
first_reply_time AS (
    SELECT 
        ticket_id AS dim_support_ticket_id,
        MIN(comment_created_at) AS first_agent_response_at
    FROM filtered_agent_comments
    GROUP BY ticket_id
),

ticket_enriched AS (
    SELECT 
      -- Primary identifiers
      ticket_source.ticket_id           AS dim_support_ticket_id,
      ticket_source.external_id,
      
      -- Foreign keys
      ticket_source.assignee_id,
      ticket_source.brand_id,
      ticket_source.forum_topic_id,
      ticket_source.organization_id     AS dim_support_organization_id,
      ticket_source.requester_id,
      ticket_source.submitter_id,
      ticket_source.group_id,
      ticket_source.custom_status_id,
      ticket_source.problem_id,
      ticket_source.ticket_form_id      AS dim_support_ticket_form_id,
      
      -- Ticket attributes
      ticket_source.ticket_type,
      ticket_source.ticket_priority,
      ticket_source.ticket_status,
      ticket_source.recipient_email,
      ticket_source.has_incidents,
      ticket_source.is_public,
      ticket_source.allow_channelback,
      ticket_source.allow_attachments,
      ticket_source.is_from_messaging_channel,
      ticket_source.ticket_url,
      
      -- GitLab custom fields 
      ticket_source.area_of_focus,
      ticket_source.support_category,
      ticket_source.ticket_stage,
      ticket_source.company_name,
      ticket_source.support_ticket_category,
      ticket_source.gitlab_install_type,
      ticket_source.is_assignee_ooo,
      ticket_source.ticket_weight,
      ticket_source.gitlab_version,
      ticket_source.customer_priority,
      ticket_source.gitlab_plan,
      ticket_source.support_resolution_codes,
      ticket_source.ticket_arr,
      ticket_source.billing_region,
      ticket_source.sales_contact_email,
      ticket_source.sales_contact_name,
      ticket_source.subscription_email,
      ticket_source.ces_score,
      ticket_source.gitlab_issue_or_merge_request,
      ticket_source.gitlab_issue,
      ticket_source.gitlab_project_path,
      ticket_source.gitlab_namespace,
      
      -- Relationship arrays
      ticket_source.merged_ticket_ids,
      ticket_source.followup_ids,
      
      -- Timestamps
      ticket_source.created_at,
      ticket_source.updated_at,
      ticket_source.due_at,
      
      -- Add ticket tags 
      ticket_tags.ticket_tags,
      
      -- Columns for downstream filtering
      IFF(CONTAINS(ticket_tags.ticket_tags, 'closed_by_merge'), TRUE, FALSE) AS is_duplicate,
      
      IFF(CONTAINS(ticket_tags.ticket_tags, 'followup_ticket'), TRUE, FALSE) AS is_follow_up,
      
      IFF(CONTAINS(ticket_tags.ticket_tags, 'autoresponder_'), TRUE, FALSE) AS is_2fa,
      
      IFF(
          CONTAINS(ticket_tags.ticket_tags, 'gitlab_issue_link')
          OR CONTAINS(ticket_tags.ticket_tags, 'gitlab_merge_request_link'),
          TRUE, 
          FALSE
      ) AS is_engineering_involved,

      solved_tickets.solved_at,

      IFF(ticket_status in ('closed', 'solved'), TRUE, FALSE) AS is_closed,

      -- Improved First Reply Time calculation
      ROUND(DATEDIFF('second', ticket_source.created_at, first_reply_time.first_agent_response_at) / 60.0, 0) AS first_reply_time_minutes

    FROM ticket_source
    LEFT JOIN ticket_tags
      ON ticket_source.ticket_id = ticket_tags.dim_support_ticket_id
    LEFT JOIN solved_tickets
      ON ticket_source.ticket_id = solved_tickets.dim_support_ticket_id
    LEFT JOIN first_reply_time
      ON ticket_source.ticket_id = first_reply_time.dim_support_ticket_id

)

SELECT * 
FROM ticket_enriched