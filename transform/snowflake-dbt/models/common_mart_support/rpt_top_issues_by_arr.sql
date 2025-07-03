{% set top_customers_limit = 999999 %}
{% set ticket_lookback_days = 7 %}

WITH arr_by_customer AS (
    -- Step 1: Get current ARR for each account
    SELECT  
        dim_crm_account_id,
        ROUND(SUM(arr), 0) AS total_arr
    FROM {{ ref('mart_arr') }}
    WHERE LOWER(subscription_status) = 'active'
        AND fiscal_year = 2026
    GROUP BY dim_crm_account_id
    ORDER BY total_arr DESC
    LIMIT {{ top_customers_limit }}  

),

customer_support_orgs AS (
    -- Step 2: Map top customers to their support organizations
    SELECT 
        arr_by_customer.dim_crm_account_id,
        arr_by_customer.total_arr,
        dim_support_organization.dim_support_organization_id,
        dim_support_organization.organization_name,
        dim_support_organization.salesforce_account_id,
        dim_crm_account.crm_account_name
    FROM arr_by_customer
    INNER JOIN {{ ref('dim_support_organization') }} AS dim_support_organization
        ON arr_by_customer.dim_crm_account_id = dim_support_organization.salesforce_account_id
    LEFT JOIN {{ ref('dim_crm_account') }} AS dim_crm_account
        ON arr_by_customer.dim_crm_account_id = dim_crm_account.dim_crm_account_id
),

customer_tickets AS (
    -- Step 3: Get all support tickets for these customers (recent period)
    SELECT 
        customer_support_orgs.dim_crm_account_id,
        customer_support_orgs.total_arr,
        customer_support_orgs.organization_name,
        customer_support_orgs.crm_account_name,
        dim_support_ticket.dim_support_ticket_id,
        dim_support_ticket.ticket_tags_array,
        fct_support_ticket.created_at
    FROM customer_support_orgs
    INNER JOIN {{ ref('fct_support_ticket') }} AS fct_support_ticket
        ON customer_support_orgs.dim_support_organization_id = fct_support_ticket.dim_support_organization_id
    INNER JOIN {{ ref('dim_support_ticket') }} AS dim_support_ticket
        ON fct_support_ticket.dim_support_ticket_id = dim_support_ticket.dim_support_ticket_id
    WHERE fct_support_ticket.created_at >= CURRENT_DATE - INTERVAL '{{ ticket_lookback_days }} days'  -- Last 7 days as default
        AND dim_support_ticket.ticket_tags_array IS NOT NULL
        AND ARRAY_TO_STRING(dim_support_ticket.ticket_tags_array, ',') LIKE '%gitlab-org%'
),

gitlab_issue_extracts AS (
    -- Step 4: Extract GitLab issue references from ticket tags using array functions
    SELECT 
        customer_tickets.dim_crm_account_id,
        customer_tickets.total_arr,
        customer_tickets.organization_name,
        customer_tickets.crm_account_name,
        customer_tickets.dim_support_ticket_id,
        customer_tickets.created_at,
        
        -- Extract individual tags that match GitLab issue patterns from array
        tag_value.value::STRING AS tag_name,
        
        -- Parse the issue ID from different tag formats
        CASE 
            WHEN tag_name LIKE 'gitlab-org_gitlab_issues_%' THEN 
                REGEXP_SUBSTR(tag_name, 'gitlab-org_gitlab_issues_([0-9]+)', 1, 1, 'i', 1)
            WHEN tag_name LIKE 'gitlab-org_customers-gitlab-com_issues_%' THEN 
                REGEXP_SUBSTR(tag_name, 'gitlab-org_customers-gitlab-com_issues_([0-9]+)', 1, 1, 'i', 1)
            WHEN tag_name LIKE 'gitlab-org_%_issues_%' THEN 
                REGEXP_SUBSTR(tag_name, '_issues_([0-9]+)', 1, 1, 'i', 1)
            ELSE NULL
        END AS issue_id_from_tag,
        
        -- Determine the project path from tag
        CASE 
            WHEN tag_name LIKE 'gitlab-org_gitlab_issues_%' THEN 'gitlab'
            WHEN tag_name LIKE 'gitlab-org_customers-gitlab-com_issues_%' THEN 'customers-gitlab-com'
            WHEN tag_name LIKE 'gitlab-org_cli_issues_%' THEN 'cli'
            WHEN tag_name LIKE 'gitlab-org_omnibus-gitlab_issues_%' THEN 'omnibus-gitlab'
            WHEN tag_name LIKE 'gitlab-org_gitlab-runner_issues_%' THEN 'gitlab-runner'
            ELSE 'other'
        END AS project_path_from_tag,
        
        -- Classify tag type
        CASE 
            WHEN tag_name LIKE '%_issues_%' THEN 'issue'
            WHEN tag_name LIKE '%_mergerequests_%' THEN 'merge_request'
            ELSE 'other'
        END AS reference_type
    FROM customer_tickets,
    LATERAL FLATTEN(customer_tickets.ticket_tags_array) AS tag_value
    WHERE (tag_name LIKE '%gitlab-org%' 
           AND (tag_name LIKE '%_issues_%' OR tag_name LIKE '%_mergerequests_%'))
),

tickets_with_gitlab_issues AS (
    -- Step 5: Filter and clean the extracted issue references
    SELECT 
        gitlab_issue_extracts.dim_crm_account_id,
        gitlab_issue_extracts.total_arr,
        gitlab_issue_extracts.organization_name,
        gitlab_issue_extracts.crm_account_name,
        gitlab_issue_extracts.dim_support_ticket_id,
        gitlab_issue_extracts.created_at,
        gitlab_issue_extracts.tag_name AS gitlab_tag,
        gitlab_issue_extracts.issue_id_from_tag::NUMBER AS issue_id,
        gitlab_issue_extracts.project_path_from_tag,
        gitlab_issue_extracts.reference_type
    FROM gitlab_issue_extracts
    WHERE gitlab_issue_extracts.issue_id_from_tag IS NOT NULL
        AND gitlab_issue_extracts.issue_id_from_tag != ''
),

issue_customer_summary AS (
    -- Step 6: Aggregate by issue - count mentions and sum ARR
    SELECT 
        tickets_with_gitlab_issues.issue_id,
        tickets_with_gitlab_issues.project_path_from_tag,
        tickets_with_gitlab_issues.reference_type,
        COUNT(DISTINCT tickets_with_gitlab_issues.dim_support_ticket_id) AS total_mentions,
        COUNT(DISTINCT tickets_with_gitlab_issues.dim_crm_account_id) AS unique_customers,
        SUM(tickets_with_gitlab_issues.total_arr) AS total_customer_arr,
        ROUND(AVG(tickets_with_gitlab_issues.total_arr), 0) AS avg_customer_arr,
        LISTAGG(DISTINCT tickets_with_gitlab_issues.crm_account_name, ', ') WITHIN GROUP (ORDER BY tickets_with_gitlab_issues.crm_account_name) AS mentioning_customers,
        MIN(tickets_with_gitlab_issues.created_at) AS first_mentioned_date,
        MAX(tickets_with_gitlab_issues.created_at) AS last_mentioned_date
    FROM tickets_with_gitlab_issues
    GROUP BY tickets_with_gitlab_issues.issue_id, tickets_with_gitlab_issues.project_path_from_tag, tickets_with_gitlab_issues.reference_type
),

final_with_issue_details AS (
    -- Step 7: Join with engineering issues to get full details
    SELECT 
        issue_customer_summary.issue_id,
        issue_customer_summary.project_path_from_tag,
        issue_customer_summary.reference_type,
        issue_customer_summary.total_mentions,
        issue_customer_summary.unique_customers,
        issue_customer_summary.total_customer_arr,
        issue_customer_summary.avg_customer_arr,
        issue_customer_summary.mentioning_customers,
        issue_customer_summary.first_mentioned_date,
        issue_customer_summary.last_mentioned_date,
        
        -- Issue details from engineering table
        engineering_issues.issue_title,
        engineering_issues.state,
        CASE 
            WHEN ARRAY_TO_STRING(engineering_issues.labels, ',') LIKE '%bug%' THEN 'Bug'
            WHEN ARRAY_TO_STRING(engineering_issues.labels, ',') LIKE '%feature%' THEN 'Feature'
            WHEN ARRAY_TO_STRING(engineering_issues.labels, ',') LIKE '%enhancement%' THEN 'Enhancement'
            ELSE engineering_issues.issue_type
        END AS issue_type,

        engineering_issues.severity_label,
        engineering_issues.priority_label,
        engineering_issues.milestone_title,
        engineering_issues.section_label,
        engineering_issues.group_label,
        engineering_issues.weight,
        engineering_issues.created_at AS issue_created_at,
        engineering_issues.updated_at AS issue_updated_at,
        engineering_issues.closed_at AS issue_closed_at,
        engineering_issues.url AS issue_url_raw,
        
        -- Calculate days open
        CASE 
            WHEN engineering_issues.closed_at IS NOT NULL THEN 
                DATEDIFF('day', engineering_issues.created_at, engineering_issues.closed_at)
            ELSE 
                DATEDIFF('day', engineering_issues.created_at, CURRENT_DATE)
        END AS days_open,
        
        -- Enhanced categorization
        CASE 
            WHEN engineering_issues.severity_label IS NULL OR engineering_issues.severity_label = 'undefined' THEN 'Not Defined'
            ELSE engineering_issues.severity_label
        END AS severity_clean,
        
        CASE 
            WHEN engineering_issues.priority_label IS NULL OR engineering_issues.priority_label = 'undefined' THEN 'Not Defined'
            ELSE engineering_issues.priority_label
        END AS priority_clean,
        
        CASE 
            WHEN engineering_issues.milestone_title IS NULL OR engineering_issues.milestone_title = '' THEN 'No Milestone'
            ELSE engineering_issues.milestone_title
        END AS milestone_clean,
        
        CASE 
            WHEN engineering_issues.section_label IS NULL OR engineering_issues.section_label = 'undefined' THEN 'Unknown'
            ELSE engineering_issues.section_label
        END AS section_clean,
        
        CASE 
            WHEN engineering_issues.group_label IS NULL OR engineering_issues.group_label = 'undefined' THEN 'Unknown'
            ELSE engineering_issues.group_label
        END AS group_clean
        
    FROM issue_customer_summary
    LEFT JOIN {{ ref('engineering_issues') }} AS engineering_issues
        ON issue_customer_summary.issue_id = engineering_issues.issue_iid 
        AND issue_customer_summary.project_path_from_tag = engineering_issues.project_path
)

SELECT 
    -- primary identifiers
    final_with_issue_details.issue_id,
    final_with_issue_details.issue_title,

    -- customer & arr fields
    final_with_issue_details.total_mentions AS mentions,
    final_with_issue_details.unique_customers,
    final_with_issue_details.total_customer_arr,
    final_with_issue_details.avg_customer_arr,
    final_with_issue_details.mentioning_customers,

    -- issue fields

    final_with_issue_details.state,
    final_with_issue_details.issue_type,
    final_with_issue_details.severity_clean AS severity,
    final_with_issue_details.priority_clean AS priority,
    final_with_issue_details.milestone_clean AS milestone,
    final_with_issue_details.weight,
    final_with_issue_details.section_clean AS section,
    final_with_issue_details.group_clean AS group_name,
    final_with_issue_details.days_open,
    REGEXP_SUBSTR(final_with_issue_details.issue_url_raw, '\\(([^)]+)\\)', 1, 1, 'i', 1) AS issue_url,

    -- date fields
    final_with_issue_details.issue_created_at,
    final_with_issue_details.issue_updated_at,
    final_with_issue_details.issue_closed_at,
    final_with_issue_details.first_mentioned_date,
    final_with_issue_details.last_mentioned_date,

    -- other fields not currently on the original report
    final_with_issue_details.project_path_from_tag AS project_path,
    final_with_issue_details.reference_type


FROM final_with_issue_details
WHERE final_with_issue_details.issue_title IS NOT NULL  -- Only include non-masked issues
ORDER BY 
  final_with_issue_details.total_mentions DESC,
  final_with_issue_details.total_customer_arr DESC
