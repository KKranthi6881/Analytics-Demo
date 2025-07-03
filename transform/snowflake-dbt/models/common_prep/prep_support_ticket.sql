{{ simple_cte([
    ('ticket_source', 'zendesk_fivetran_ticket_source'),
    ('ticket_tags_source', 'zendesk_fivetran_ticket_tag_source'),
    ('ticket_field_history', 'prep_support_ticket_field_history'),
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
      ticket_tags.ticket_tags_array,
      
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

      IFF(ticket_status in ('closed', 'solved'), TRUE, FALSE) AS is_closed

    FROM ticket_source
    LEFT JOIN ticket_tags
      ON ticket_source.ticket_id = ticket_tags.dim_support_ticket_id
    LEFT JOIN solved_tickets
      ON ticket_source.ticket_id = solved_tickets.dim_support_ticket_id

)

SELECT * 
FROM ticket_enriched