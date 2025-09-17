{{ simple_cte([
    ('ticket_source', 'zendesk_fivetran_ticket_source'),
    ('prep_tags_flags', 'prep_support_ticket_tags_and_flags'),
    ('prep_timestamps', 'prep_support_ticket_timestamps'),
    ('prep_sla', 'prep_support_ticket_sla')
]) }},

final AS (

  SELECT
    -- Primary identifier
    ticket_source.ticket_id AS dim_support_ticket_id,

    -- Ticket attributes
    ticket_source.ticket_type,
    ticket_source.ticket_priority,
    prep_timestamps.ticket_priority_at_first_reply,
    prep_sla.ticket_sla_policy_at_first_reply,
    ticket_source.ticket_status,
    ticket_source.recipient_email,
    ticket_source.has_incidents,
    ticket_source.ticket_url,
    ticket_source.submission_channel,

    -- ticket tags
    prep_tags_flags.ticket_tags,
    prep_tags_flags.ticket_tags_array,

    -- GitLab custom fields 
    ticket_source.area_of_focus,
    ticket_source.support_category,
    ticket_source.ticket_stage,
    ticket_source.company_name,
    ticket_source.support_ticket_category,
    ticket_source.gitlab_install_type,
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
    ticket_source.gitlab_namespace

  FROM ticket_source
  LEFT JOIN prep_timestamps
    ON ticket_source.ticket_id = prep_timestamps.dim_support_ticket_id
  LEFT JOIN prep_tags_flags
    ON ticket_source.ticket_id = prep_tags_flags.dim_support_ticket_id
  LEFT JOIN prep_sla
    ON ticket_source.ticket_id = prep_sla.dim_support_ticket_id

)

SELECT *
FROM final