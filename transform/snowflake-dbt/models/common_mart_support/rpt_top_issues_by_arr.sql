{% set ticket_lookback_days = 60 %}
{% set fiscal_year = 2026 %}

WITH arr_by_customer AS (
    -- Step 1: Get current ARR for each account
    SELECT  
      dim_crm_account_id,
      ROUND(SUM(arr), 0)                       AS total_arr
    FROM {{ ref('mart_arr') }}
    WHERE LOWER(subscription_status) = 'active'
        AND fiscal_year = {{ fiscal_year }}
    GROUP BY dim_crm_account_id
),

customer_support_orgs AS (
    -- Step 2: Map top customers to their support organizations
    SELECT 
      arr_by_customer.dim_crm_account_id                    AS dim_crm_account_id,
      arr_by_customer.total_arr                             AS total_arr,
      dim_support_organization.dim_support_organization_id  AS dim_support_organization_id,
      dim_support_organization.organization_name            AS organization_name,
      dim_support_organization.salesforce_account_id        AS salesforce_account_id,
      dim_crm_account.crm_account_name                      AS crm_account_name
    FROM arr_by_customer
    INNER JOIN {{ ref('dim_support_organization') }} AS dim_support_organization
        ON arr_by_customer.dim_crm_account_id = dim_support_organization.salesforce_account_id
    LEFT JOIN {{ ref('dim_crm_account') }} AS dim_crm_account
        ON arr_by_customer.dim_crm_account_id = dim_crm_account.dim_crm_account_id
),

customer_tickets AS (
    -- Step 3: Get all support tickets for these customers within lookback period
    -- Only include tickets that have gitlab-org tags to reduce processing
    SELECT 
        customer_support_orgs.dim_crm_account_id        AS dim_crm_account_id,
        customer_support_orgs.total_arr                 AS total_arr,
        customer_support_orgs.organization_name         AS organization_name,
        customer_support_orgs.crm_account_name          AS crm_account_name,
        dim_support_ticket.dim_support_ticket_id        AS dim_support_ticket_id,
        dim_support_ticket.ticket_tags_array            AS ticket_tags_array,
        fct_support_ticket.created_at                   AS created_at
    FROM customer_support_orgs
    INNER JOIN {{ ref('fct_support_ticket') }} AS fct_support_ticket
        ON customer_support_orgs.dim_support_organization_id = fct_support_ticket.dim_support_organization_id
    INNER JOIN {{ ref('dim_support_ticket') }} AS dim_support_ticket
        ON fct_support_ticket.dim_support_ticket_id = dim_support_ticket.dim_support_ticket_id
    WHERE fct_support_ticket.created_at >= CURRENT_DATE - INTERVAL '{{ ticket_lookback_days }} days'
        AND dim_support_ticket.ticket_tags_array IS NOT NULL
        AND ARRAY_TO_STRING(dim_support_ticket.ticket_tags_array, ',') LIKE '%gitlab-org%'
),

gitlab_issue_extracts AS (
  -- Step 4: Extract GitLab issue references from ticket tags using array functions
  -- Parse issue IDs and project paths from various tag formats
  SELECT 
    customer_tickets.dim_crm_account_id             AS dim_crm_account_id,
    customer_tickets.total_arr                      AS total_arr,
    customer_tickets.organization_name              AS organization_name,
    customer_tickets.crm_account_name               AS crm_account_name,
    customer_tickets.dim_support_ticket_id          AS dim_support_ticket_id,
    customer_tickets.created_at                     AS created_at,
    
    -- Extract individual tags that match GitLab issue patterns from array
    tag_value.value::STRING                         AS tag_name,
    
    -- Parse the issue ID from different tag formats using regex
    CASE 
      WHEN tag_name LIKE 'gitlab-org_gitlab_issues_%' 
        THEN REGEXP_SUBSTR(tag_name, 'gitlab-org_gitlab_issues_([0-9]+)', 1, 1, 'i', 1)
      WHEN tag_name LIKE 'gitlab-org_customers-gitlab-com_issues_%' 
        THEN REGEXP_SUBSTR(tag_name, 'gitlab-org_customers-gitlab-com_issues_([0-9]+)', 1, 1, 'i', 1)
      WHEN tag_name LIKE 'gitlab-org_%_issues_%' 
        THEN REGEXP_SUBSTR(tag_name, '_issues_([0-9]+)', 1, 1, 'i', 1)
      ELSE NULL
    END                                             AS issue_id_from_tag,
    
    -- Determine the project path from tag pattern
    CASE 
      WHEN tag_name LIKE 'gitlab-org_gitlab_issues_%' THEN 'gitlab'
      WHEN tag_name LIKE 'gitlab-org_customers-gitlab-com_issues_%' THEN 'customers-gitlab-com'
      WHEN tag_name LIKE 'gitlab-org_cli_issues_%' THEN 'cli'
      WHEN tag_name LIKE 'gitlab-org_omnibus-gitlab_issues_%' THEN 'omnibus-gitlab'
      WHEN tag_name LIKE 'gitlab-org_gitlab-runner_issues_%' THEN 'gitlab-runner'
      ELSE 'other'
    END                                             AS project_path_from_tag,
    
    -- Classify reference type (issue vs merge request)
    CASE 
      WHEN tag_name LIKE '%_issues_%' THEN 'issue'
      WHEN tag_name LIKE '%_mergerequests_%' THEN 'merge_request'
      ELSE 'other'
    END                                             AS reference_type
  FROM customer_tickets,
  LATERAL FLATTEN(customer_tickets.ticket_tags_array) AS tag_value
  WHERE (tag_name LIKE '%gitlab-org%' 
    AND (tag_name LIKE '%_issues_%' OR tag_name LIKE '%_mergerequests_%'))
),

tickets_with_gitlab_issues AS (
  -- Step 5: Filter and clean the extracted issue references
  -- Only keep records with valid issue IDs
  SELECT 
    gitlab_issue_extracts.dim_crm_account_id        AS dim_crm_account_id,
    gitlab_issue_extracts.total_arr                 AS total_arr,
    gitlab_issue_extracts.organization_name         AS organization_name,
    gitlab_issue_extracts.crm_account_name          AS crm_account_name,
    gitlab_issue_extracts.dim_support_ticket_id     AS dim_support_ticket_id,
    gitlab_issue_extracts.created_at                AS created_at,
    gitlab_issue_extracts.tag_name                  AS gitlab_tag,
    gitlab_issue_extracts.issue_id_from_tag::NUMBER AS issue_id,
    gitlab_issue_extracts.project_path_from_tag     AS project_path_from_tag,
    gitlab_issue_extracts.reference_type            AS reference_type
  FROM gitlab_issue_extracts
  WHERE gitlab_issue_extracts.issue_id_from_tag IS NOT NULL
      AND gitlab_issue_extracts.issue_id_from_tag != ''
),

issue_customer_summary AS (
  -- Step 6: Aggregate by issue - count mentions and sum ARR (without ranking yet)
  -- Create lists of support tickets and customers for each issue
  SELECT 
      tickets_with_gitlab_issues.issue_id             AS issue_id,
      tickets_with_gitlab_issues.project_path_from_tag AS project_path_from_tag,
      tickets_with_gitlab_issues.reference_type       AS reference_type,
      
      -- Count metrics
      COUNT(DISTINCT tickets_with_gitlab_issues.dim_support_ticket_id) AS total_mentions,
      COUNT(DISTINCT tickets_with_gitlab_issues.dim_crm_account_id)    AS unique_customers,
      
      -- ARR metrics (actual values for ranking)
      SUM(tickets_with_gitlab_issues.total_arr)       AS total_customer_arr,
      
      -- Lists of related tickets and customers (now showing customer names)
      LISTAGG(DISTINCT tickets_with_gitlab_issues.dim_support_ticket_id::STRING, ', ') 
          WITHIN GROUP (ORDER BY (SELECT NULL))       AS support_ticket_ids,
      LISTAGG(DISTINCT COALESCE(tickets_with_gitlab_issues.crm_account_name, 'Unknown Customer'), ', ') 
          WITHIN GROUP (ORDER BY (SELECT NULL))       AS mentioning_customer_names,
          
      -- Date range of mentions
      MIN(tickets_with_gitlab_issues.created_at)      AS first_mentioned_date,
      MAX(tickets_with_gitlab_issues.created_at)      AS last_mentioned_date
  FROM tickets_with_gitlab_issues
  GROUP BY 1,2,3
),

final_with_issue_details AS (
  -- Step 7: Join with engineering issues to get full details and calculate final ranking
  -- Enrich customer data with GitLab issue metadata and calculated fields
  SELECT 
    issue_customer_summary.issue_id                 AS issue_id,
    issue_customer_summary.project_path_from_tag    AS project_path_from_tag,
    issue_customer_summary.reference_type           AS reference_type,
    issue_customer_summary.total_mentions           AS total_mentions,
    issue_customer_summary.unique_customers         AS unique_customers,
    
    -- Calculate ARR rank AFTER filtering out confidential issues
    RANK() OVER (ORDER BY issue_customer_summary.total_customer_arr DESC) AS arr_rank,
    
    -- Customer names and ticket details
    issue_customer_summary.mentioning_customer_names AS mentioning_customer_names,
    issue_customer_summary.support_ticket_ids       AS support_ticket_ids,
    issue_customer_summary.first_mentioned_date     AS first_mentioned_date,
    issue_customer_summary.last_mentioned_date      AS last_mentioned_date,
    
    -- Issue details from engineering table
    engineering_issues.issue_title                  AS issue_title,
    engineering_issues.state                        AS state,
    
    -- Classify issue type based on labels with fallback to issue_type field
    CASE 
      WHEN ARRAY_TO_STRING(engineering_issues.labels, ',') LIKE '%bug%' THEN 'Bug'
      WHEN ARRAY_TO_STRING(engineering_issues.labels, ',') LIKE '%feature%' THEN 'Feature'
      WHEN ARRAY_TO_STRING(engineering_issues.labels, ',') LIKE '%enhancement%' THEN 'Enhancement'
      ELSE engineering_issues.issue_type
    END                                                           AS issue_type,

    engineering_issues.severity_label                             AS severity_label,
    engineering_issues.priority_label                             AS priority_label,
    engineering_issues.milestone_title                            AS milestone_title,
    engineering_issues.section_label                              AS section_label,
    engineering_issues.group_label                                AS group_label,
    engineering_issues.weight                                     AS weight,
    engineering_issues.created_at                                 AS issue_created_at,
    engineering_issues.updated_at                                 AS issue_updated_at,
    engineering_issues.closed_at                                  AS issue_closed_at,
    engineering_issues.url                                        AS issue_url_raw,
    
    -- Calculate days the issue has been open and cater to tickets that are still open where the closed_at is null
    COALESCE(
      DATEDIFF('day', engineering_issues.created_at, engineering_issues.closed_at),
      DATEDIFF('day', engineering_issues.created_at, CURRENT_DATE)
    )                                                             AS days_open,
    
    -- Clean up null values for better reporting
    COALESCE(engineering_issues.severity_label, 'undefined')      AS severity_clean,
    COALESCE(engineering_issues.priority_label, 'undefined')      AS priority_clean,
    COALESCE(engineering_issues.milestone_title, 'undefined')     AS milestone_clean,
    COALESCE(engineering_issues.section_label, 'undefined')       AS section_clean,
    COALESCE(engineering_issues.group_label, 'undefined')         AS group_clean
      
  FROM issue_customer_summary
  LEFT JOIN {{ ref('engineering_issues') }} AS engineering_issues
      ON issue_customer_summary.issue_id = engineering_issues.issue_iid 
      AND issue_customer_summary.project_path_from_tag = engineering_issues.project_path
  WHERE engineering_issues.issue_title IS NOT NULL  -- Only include non-masked (i.e. non-confidential) issues
)

SELECT 
   -- Primary identifiers
   issue_id                                            AS issue_id,
   issue_title                                         AS issue_title,

   -- Customer impact metrics
   total_mentions                                      AS mentions,
   unique_customers                                    AS unique_customers,
   
   -- ARR rank (1 = highest ARR among non-confidential issues)
   arr_rank                                            AS arr_rank,
   
   -- Customer names and ticket details
   mentioning_customer_names                           AS mentioning_customer_names,
   support_ticket_ids                                  AS support_ticket_ids,

   -- Issue classification and status
   state                                               AS state,
   issue_type                                          AS issue_type,
   severity_clean                                      AS severity,
   priority_clean                                      AS priority,
   milestone_clean                                     AS milestone,
   weight                                              AS weight,
   section_clean                                       AS section,
   group_clean                                         AS group_name,
   days_open                                           AS days_open,
   
   -- Extract clean URL from parentheses in the raw URL field
   REGEXP_SUBSTR(issue_url_raw, '\\(([^)]+)\\)', 1, 1, 'i', 1) AS issue_url,

   -- Date tracking
   issue_created_at                                    AS issue_created_at,
   issue_updated_at                                    AS issue_updated_at,
   issue_closed_at                                     AS issue_closed_at,
   first_mentioned_date                                AS first_mentioned_date,
   last_mentioned_date                                 AS last_mentioned_date,

   -- Additional metadata
   project_path_from_tag                               AS project_path

FROM final_with_issue_details
ORDER BY arr_rank ASC  -- Order by ARR rank (1 = highest ARR)