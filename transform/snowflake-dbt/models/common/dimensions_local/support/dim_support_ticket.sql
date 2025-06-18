{{ simple_cte([
    ('source', 'prep_support_ticket')
]) }},

final AS (

  SELECT 
    -- Primary identifiers
    dim_support_ticket_id,
    external_id,

    -- Foreign keys
    assignee_id,
    brand_id,
    forum_topic_id,
    dim_support_organization_id,
    requester_id,
    submitter_id,
    group_id,
    custom_status_id,
    problem_id,
    dim_support_ticket_form_id,

    -- Ticket attributes
    ticket_type,
    ticket_priority,
    ticket_status,
    recipient_email,
    has_incidents,
    is_public,
    allow_channelback,
    allow_attachments,
    ticket_url,

    -- GitLab custom fields 
    area_of_focus,
    support_category,
    ticket_stage,
    company_name,
    support_ticket_category,
    gitlab_install_type,
    is_assignee_ooo,
    ticket_weight,
    gitlab_version,
    customer_priority,
    gitlab_plan,
    support_resolution_codes,
    ticket_arr,
    billing_region,
    sales_contact_email,
    sales_contact_name,
    subscription_email,
    ces_score,
    gitlab_issue_or_merge_request,
    gitlab_issue,
    gitlab_project_path,
    gitlab_namespace,
    merged_ticket_ids,
    followup_ids,

    -- Timestamps
    created_at,
    updated_at,
    due_at,

    -- Classifiers
    ticket_tags,
    is_duplicate,
    is_follow_up,
    is_2fa,
    is_engineering_involved,
    is_closed

  FROM source

)

SELECT * 
FROM final