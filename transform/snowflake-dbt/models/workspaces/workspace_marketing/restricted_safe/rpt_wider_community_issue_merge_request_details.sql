{{ config(
    materialized='table'
) }}

-- ============================================================
-- RPT COMMUNITY CONTRIBUTIONS MODEL
-- ============================================================
-- Purpose: Combines community contribution merge requests, 
--          issues, and associated user/account data
-- ============================================================


-- ============================================================
-- 1. CI/CD PROJECTS & MERGE REQUESTS
-- ============================================================

WITH cicd_projects AS (
    SELECT DISTINCT 
        project_id,
        latest_released_at::DATE AS release_date,
        state,
        name AS cicd_user_name,
        description,
        visibility_level
    FROM {{ ref('gitlab_dotcom_catalog_resources') }}
    WHERE state = 1 
        AND visibility_level = 20  -- public only
),

ci_cd_mrs AS (
    SELECT
        dmr.merge_request_id,
        dmr.merge_request_internal_id,
        dmr.merge_request_state,
        dmr.merge_request_title,
        dmr.merge_request_description,
        du.user_name,
        dmr.merged_at,
        dmr.labels,
        dmr.is_part_of_product,
        du.user_id AS author_id,
        cicd.*,
        ROW_NUMBER() OVER (
            PARTITION BY merge_request_id 
            ORDER BY dmr.merged_at DESC
        ) AS merge_request_order,
        ARRAY_TO_STRING(
            REGEXP_SUBSTR_ALL(masked_label_title, 'group::([^,]+)', 1, 1, 'e'),
            ', '
        ) AS group_name
    FROM {{ ref('dim_merge_request') }} dmr
    INNER JOIN cicd_projects cicd
        ON dmr.dim_project_sk = cicd.project_id
    LEFT JOIN {{ ref('dim_user') }} du
        ON dmr.dim_user_author_sk = du.dim_user_sk
    WHERE dmr.merge_request_state = 'merged' 
        AND cicd.visibility_level = 20
    QUALIFY merge_request_order = 1
    ORDER BY merged_at DESC, cicd.project_id, dmr.merge_request_id
),

cicd_mr AS (
    SELECT
        merged_at,
        author_id,
        merge_request_id,
        merge_request_state,
        merge_request_title,
        merge_request_description,
        is_part_of_product,
        group_name
    FROM ci_cd_mrs
    WHERE user_name NOT LIKE 'project_%_bot_%'
        AND user_name NOT IN ('leetickett', 'TickettEnterprises')
        AND user_name NOT IN (
            SELECT DISTINCT USER_ID 
            FROM {{ ref('team_member_history') }}
        )
),

-- ============================================================
-- 2. CI/CD ISSUES
-- ============================================================

cicd_projects_issues AS (
    SELECT DISTINCT 
        cicd.project_id,
        cicd.latest_released_at::DATE AS release_date,
        dmr.issue_id,
        cicd.state,
        cicd.name AS cicd_user_name,
        cicd.description,
        cicd.visibility_level
    FROM {{ ref('gitlab_dotcom_catalog_resources') }} cicd
    LEFT JOIN {{ ref('dim_issue') }} dmr
        ON dmr.dim_project_sk = cicd.project_id
    WHERE state = 1 
        AND visibility_level = 20
    ORDER BY release_date DESC
),

-- ============================================================
-- 3. CONTRIBUTING ORGANIZATION USERS
-- ============================================================

contributing_org_users AS (
    SELECT
        TRIM(user_names.value) AS contributor_username,
        contributor_organization,
        sfdc_account_id AS crm_account_id
    FROM {{ ref('sheetload_gitlab_contributing_organizations') }},
        TABLE(
            FLATTEN(
                STRTOK_TO_ARRAY(
                    TRIM(REGEXP_REPLACE(CONTRIBUTOR_USERNAMES, '\\\n|\"', ''), '[]'),
                    ','
                )
            )
        ) user_names
),

contributing_org_users_with_id AS (
    SELECT
        c.contributor_username,
        c.contributor_organization,
        c.crm_account_id,
        u.user_id
    FROM contributing_org_users c
    LEFT JOIN {{ ref('dim_user') }}  u
        ON u.user_name = c.contributor_username
    WHERE u.user_id IS NOT NULL
),

-- ============================================================
-- 4. COCREATE ACCOUNTS
-- ============================================================

cocreate_accounts AS (
    SELECT DISTINCT crm_account_id
    FROM {{ ref('sheetload_cocreate_status_pipeline_source') }}
),

-- ============================================================
-- 5. PRODUCT COMMUNITY CONTRIBUTION MRs
-- ============================================================

product_community_contribution_mrs AS (
    SELECT 
        dmr.*,
        section_label AS section,
        stage_label AS team,
        group_label AS org_group_name,
        dmr.created_at AS merge_request_created_at,
        dmr.updated_at AS merge_request_updated_at,
        DATE_TRUNC('month', merged_at) AS merge_month,
        labels AS label_array,
        du.user_name,
        CASE
            WHEN merge_request_state = 'closed' THEN COALESCE(dmr.updated_at, CURRENT_DATE)
            WHEN merge_request_state = 'merged' THEN COALESCE(merged_at, CURRENT_DATE)
            ELSE CURRENT_DATE
        END AS last_date_reported,
        DATEDIFF('day', dmr.created_at, last_date_reported) AS mr_age,
        TRUE AS is_part_of_product,
        ARRAY_TO_STRING(
            REGEXP_SUBSTR_ALL(masked_label_title, 'group::([^,]+)', 1, 1, 'e'),
            ', '
        ) AS group_name
    FROM {{ ref('engineering_merge_requests') }} dmr
    LEFT JOIN {{ ref('dim_user') }} du
        ON dmr.author_id = du.dim_user_id
    WHERE ARRAY_CONTAINS('community contribution'::VARIANT, labels)
),

product_community_contribution_mrs_all AS (
    SELECT 
        dmr.*,
        dmr.created_at AS merge_request_created_at,
        dmr.updated_at AS merge_request_updated_at,
        DATE_TRUNC('month', dmr.merged_at) AS merge_month,
        dmr.labels AS label_array,
        du.dim_user_id AS author_id,
        du.user_name,
        closed_user.user_name AS closed_user,
        CASE
            WHEN merge_request_state = 'closed' THEN COALESCE(dmr.updated_at, CURRENT_DATE)
            WHEN merge_request_state = 'merged' THEN COALESCE(dmr.merged_at, CURRENT_DATE)
            ELSE CURRENT_DATE
        END AS last_date_reported,
        DATEDIFF('day', dmr.created_at, last_date_reported) AS mr_age,
        ARRAY_TO_STRING(
            REGEXP_SUBSTR_ALL(masked_label_title, 'group::([^,]+)', 1, 1, 'e'),
            ', '
        ) AS group_name
    FROM {{ ref('dim_merge_request') }} dmr
    LEFT JOIN {{ ref('dim_user') }} du
        ON dmr.dim_user_author_sk = du.dim_user_sk
    LEFT JOIN {{ ref('dim_user') }} closed_user
        ON NVL(dmr.dim_user_merged_by_sk, dmr.dim_user_latest_closed_by_sk) = closed_user.dim_user_sk
    LEFT JOIN {{ ref('dim_project') }} dp
        ON dmr.dim_project_sk = dp.dim_project_sk
    WHERE ARRAY_CONTAINS('community contribution'::VARIANT, labels)
        AND visibility_level != 'private'
),

community_mr_authors AS (
    SELECT
        COALESCE(mrs.merged_at, mrs.created_at) AS merged_at,
        author_id,
        merge_request_id,
        merge_request_state,
        merge_request_title,
        merge_request_description,
        mrs.is_part_of_product,
        ARRAY_TO_STRING(
            REGEXP_SUBSTR_ALL(masked_label_title, 'group::([^,]+)', 1, 1, 'e'),
            ', '
        ) AS group_name
    FROM product_community_contribution_mrs mrs
),

community_mr_authors_all AS (
    SELECT
        COALESCE(mrs.merged_at, mrs.created_at) AS merged_at,
        author_id,
        merge_request_id,
        merge_request_state,
        merge_request_title,
        merge_request_description,
        mrs.is_part_of_product,
        ARRAY_TO_STRING(
            REGEXP_SUBSTR_ALL(masked_label_title, 'group::([^,]+)', 1, 1, 'e'),
            ', '
        ) AS group_name
    FROM product_community_contribution_mrs_all mrs
),

-- ============================================================
-- 6. MERGE REQUEST SUMMARY (All Sources)
-- ============================================================

mr_summary AS (
    SELECT 
        'Merge Request' AS type,
        'cicd' AS mr_type,
        *
    FROM cicd_mr
    
    UNION ALL
    
    SELECT 
        'Merge Request' AS type,
        'application' AS mr_type,
        *
    FROM community_mr_authors
    
    UNION ALL
    
    SELECT 
        'Merge Request' AS type,
        'company' AS mr_type,
        mrs_all.*
    FROM community_mr_authors_all mrs_all
    LEFT JOIN community_mr_authors mrs
        ON mrs_all.merge_request_id = mrs.merge_request_id
    WHERE mrs.merge_request_id IS NULL
),

-- ============================================================
-- 7. ISSUE SUMMARY
-- ============================================================

issue_summary AS (
    SELECT
        'Issue' AS type,
        '' AS mr_type,
        issue_closed_at AS closed_at,
        created_user.dim_user_id AS author_id,
        dim_issue_id AS issue_id,
        issue_state AS merge_request_state,
        issue_title,
        issue_description,
        i.is_part_of_product,
        ARRAY_TO_STRING(
            REGEXP_SUBSTR_ALL(masked_label_title, 'group::([^,]+)', 1, 1, 'e'),
            ', '
        ) AS group_name
    FROM {{ ref('dim_issue') }} i
    LEFT JOIN {{ ref('dim_user') }} created_user
        ON i.dim_user_author_sk = created_user.dim_user_sk
    LEFT JOIN contributing_org_users_with_id org
        ON created_user.user_id = org.user_id
    LEFT JOIN cicd_projects_issues cicd_issue
        ON i.dim_issue_id = cicd_issue.issue_id
    LEFT JOIN cocreate_accounts cocreate
        ON org.crm_account_id = cocreate.crm_account_id
    WHERE i.is_part_of_product
        AND (
            ARRAY_CONTAINS('community contribution'::VARIANT, i.labels)
            OR cicd_issue.issue_id IS NOT NULL
        )
),

-- ============================================================
-- 8. COMBINED MR + ISSUE SUMMARY
-- ============================================================

mr_issue_summary AS (
    SELECT * FROM mr_summary
    UNION ALL
    SELECT * FROM issue_summary
),

-- ============================================================
-- 9. CO-CREATE ORGANIZATION DATA
-- ============================================================

mr_issue_summary_co_create_org AS (
    SELECT
        s.type,
        s.mr_type,
        s.author_id,
        CASE WHEN s.type = 'Merge Request' THEN merge_request_id END AS mr_id,
        CASE WHEN s.type = 'Issue' THEN merge_request_id END AS issue_id,
        u.crm_account_id,
        CASE WHEN c.crm_account_id IS NOT NULL THEN 'Yes' END AS is_cocreate_account,
        s.group_name
    FROM mr_issue_summary s
    LEFT JOIN contributing_org_users_with_id u
        ON s.author_id = u.user_id
    LEFT JOIN cocreate_accounts c
        ON u.crm_account_id = c.crm_account_id  
),

-- ============================================================
-- 10. ACCOUNT ARR SUMMARY
-- ============================================================

mart_arr_summary AS (
    SELECT
        o.dim_crm_account_id,
        o.crm_account_name,
        SUM(new_logo_count) AS new_logo_count,
        SUM(booked_net_arr) AS booked_net_arr
    FROM {{ ref('mart_crm_opportunity') }} o
    GROUP BY ALL
    ORDER BY 1, 2, 3
),

-- ============================================================
-- 11. FINAL SELECT WITH ALL DIMENSIONS
-- ============================================================

final_join AS (
    SELECT 
        -- Core contribution data
        r.*,
        
        -- Issue attributes
        i.dim_epic_sk AS issue_dim_epic_sk,
        i.dim_namespace_sk AS issue_dim_namespace_sk,
        i.is_security_issue,
        i.lock_version AS issue_lock_version,
        i.due_date AS issue_due_date,
        i.issue_state_id,
        i.upvote_count AS issue_upvote_count,
        i.ultimate_parent_namespace_id AS issue_ultimate_parent_namespace_id,
        i.service_desk_reply_to AS issue_service_desk_reply_to,
        i.moved_to_id AS issue_moved_to_id,
        i.is_deleted AS issue_is_deleted,
        i.labels AS issue_labels,
        i.relative_position AS issue_relative_position,
        i.has_discussion_locked AS issue_has_discussion_locked,
        i.created_at AS issue_created_at,
        i.dbt_created_at AS issue_dbt_created_at,
        i.issue_title,
        i.is_deleted_updated_at AS issue_is_deleted_updated_at,
        i.created_date_id AS issue_created_date_id,
        i.weight AS issue_weight,
        i.issue_type,
        i.dim_user_closed_by_sk AS issue_dim_user_closed_by_sk,
        i.time_estimate AS issue_time_estimate,
        i.first_associated_with_milestone_at,
        i.first_added_to_board_at,
        i.dbt_updated_at AS issue_dbt_updated_at,
        i.dim_user_last_edited_by_sk AS issue_dim_user_last_edited_by_sk,
        i.issue_url,
        i.sprint_id AS issue_sprint_id,
        i.is_included_in_engineering_metrics AS issue_is_included_in_engineering_metrics,
        i.dim_project_sk AS issue_dim_project_sk,
        i.issue_description,
        i.masked_label_title AS issue_masked_label_title,
        i.is_part_of_product AS issue_is_part_of_product,
        i.model_updated_date AS issue_model_updated_date,
        i.dim_milestone_sk AS issue_dim_milestone_sk,
        i.created_by AS issue_created_by,
        i.is_confidential AS issue_is_confidential,
        i.model_created_date AS issue_model_created_date,
        i.updated_at AS issue_updated_at,
        i.issue_closed_at,
        i.issue_state,
       -- i.issue_id,
        i.milestone_due_date AS issue_milestone_due_date,
        i.is_community_contributor_related AS issue_is_community_contributor_related,
        i.issue_internal_id,
        i.first_mentioned_in_commit_at,
        i.dim_user_author_sk AS issue_dim_user_author_sk,
        i.first_weight_set_at,
        i.dim_issue_sk,
        i.severity AS issue_severity,
        i.dim_user_updated_by_sk AS issue_dim_user_updated_by_sk,
        i.duplicated_to_id AS issue_duplicated_to_id,
        i.priority AS issue_priority,
        i.issue_last_edited_at,
        i.milestone_title AS issue_milestone_title,
        i.dim_plan_sk_at_creation AS issue_dim_plan_sk_at_creation,
        i.is_internal_issue AS issue_is_internal_issue,
        --i.dim_issue_id,
        i.updated_by AS issue_updated_by,
        
        -- Merge request attributes
        m.dim_merge_request_id,
        m.dim_project_sk AS mr_dim_project_sk,
        m.dim_project_sk_target AS mr_dim_project_sk_target,
        m.dim_namespace_sk AS mr_dim_namespace_sk,
        m.ultimate_parent_namespace_id AS mr_ultimate_parent_namespace_id,
        m.dim_plan_sk_at_creation AS mr_dim_plan_sk_at_creation,
        m.dim_milestone_sk AS mr_dim_milestone_sk,
        m.dim_user_last_edited_by_sk AS mr_dim_user_last_edited_by_sk,
        m.dim_user_merged_by_sk AS mr_dim_user_merged_by_sk,
        m.dim_user_latest_closed_by_sk AS mr_dim_user_latest_closed_by_sk,
        m.dim_ci_pipeline_sk_head AS mr_dim_ci_pipeline_sk_head,
        m.latest_merge_request_diff_id AS mr_latest_merge_request_diff_id,
        m.merge_request_internal_id,
        m.merge_request_title,
        m.merge_request_description,
        m.is_merge_to_master AS mr_is_merge_to_master,
        m.merge_error AS mr_merge_error,
        m.approvals_before_merge AS mr_approvals_before_merge,
        m.lock_version AS mr_lock_version,
        m.time_estimate AS mr_time_estimate,
        m.merge_request_state,
        m.merge_request_status,
        m.does_merge_when_pipeline_succeeds AS mr_does_merge_when_pipeline_succeeds,
        m.does_squash AS mr_does_squash,
        m.is_discussion_locked AS mr_is_discussion_locked,
        m.does_allow_maintainer_to_push AS mr_does_allow_maintainer_to_push,
        m.created_at AS mr_created_at,
        m.labels AS mr_labels,
        m.masked_label_title AS mr_masked_label_title,
        m.merge_request_last_edited_at AS mr_merge_request_last_edited_at,
        m.is_community_contributor_related AS mr_is_community_contributor_related,
        m.is_included_in_engineering_metrics AS mr_is_included_in_engineering_metrics,
        m.is_part_of_product AS mr_is_part_of_product,
        m.namespace_is_internal AS mr_namespace_is_internal,
        m.merged_at,
        m.first_comment_at AS mr_first_comment_at,
        m.first_commit_at AS mr_first_commit_at,
        
        -- User attributes
        u.user_type_id AS user_user_type_id,
        u.highest_paid_subscription_plan_id AS user_highest_paid_subscription_plan_id,
        u.users_name AS user_users_name,
        u.days_from_account_creation_to_last_activity AS user_days_from_account_creation_to_last_activity,
        u.account_age AS user_account_age,
        u.preferred_language AS user_preferred_language,
        u.jobs_to_be_done AS user_jobs_to_be_done,
        u.group_view AS user_group_view,
        u.it_job_title_hierarchy AS user_it_job_title_hierarchy,
        u.color_scheme AS user_color_scheme,
        u.dbt_updated_at AS user_dbt_updated_at,
        u.email AS user_email,
        u.user_name AS user_user_name,
        u.for_business_use AS user_for_business_use,
        u.commit_email_domain AS user_commit_email_domain,
        u.is_notified_of_own_activity AS user_is_notified_of_own_activity,
        u.include_private_contributions AS user_include_private_contributions,
        u.text_editor_type AS user_text_editor_type,
        u.last_sign_in_date AS user_last_sign_in_date,
        u.has_create_team_permissions AS user_has_create_team_permissions,
        u.created_by_id AS user_created_by_id,
        u.account_age_cohort AS user_account_age_cohort,
        u.timezone AS user_timezone,
        u.last_activity_date AS user_last_activity_date,
        u.updated_by AS user_updated_by,
        u.is_external_user AS user_is_external_user,
        u.current_sign_in_at AS user_current_sign_in_at,
        u.early_access_program_participant AS user_early_access_program_participant,
        u.is_valuable_signup AS user_is_valuable_signup,
        u.is_private_profile AS user_is_private_profile,
        u.public_email_domain AS user_public_email_domain,
        u.color_mode AS user_color_mode,
        u.is_admin AS user_is_admin,
        u.has_hide_project_limit_enabled AS user_has_hide_project_limit_enabled,
        u.has_hide_no_password_enabled AS user_has_hide_no_password_enabled,
        u.dashboard AS user_dashboard,
        u.is_auditor AS user_is_auditor,
        u.dbt_created_at AS user_dbt_created_at,
        u.identity_provider AS user_identity_provider,
        u.has_create_group_permissions AS user_has_create_group_permissions,
        u.remember_created_at AS user_remember_created_at,
        u.user_state AS dim_user_state,
        u.sign_in_count AS user_sign_in_count,
        u.updated_at AS user_updated_at,
        u.is_bot AS user_is_bot,
        u.job_title AS user_job_title,
        u.locked_at AS user_locked_at,
        u.notification_email_domain AS user_notification_email_domain,
        u.email_domain AS user_email_domain,
        u.country AS user_country,
        u.commit_email_domain_classification AS user_commit_email_domain_classification,
        u.registration_objective AS user_registration_objective,
        u.role AS user_role,
        u.theme AS user_theme,
        u.is_blocked_user AS user_is_blocked_user,
        u.user_id AS user_user_id,
        u.created_at AS user_created_at,
        u.dim_user_sk AS user_dim_user_sk,
        u.model_updated_date AS user_model_updated_date,
        u.user_locked AS user_user_locked,
        u.email_domain_classification AS user_email_domain_classification,
        u.layout AS user_layout,
        u.project_view AS user_project_view,
        u.has_hide_no_ssh_key_enabled AS user_has_hide_no_ssh_key_enabled,
        u.last_sign_in_at AS user_last_sign_in_at,
        u.public_email_domain_classification AS user_public_email_domain_classification,
        u.model_created_date AS user_model_created_date,
        u.created_by AS user_created_by,
        u.notification_email_domain_classification AS user_notification_email_domain_classification,
        u.employee_count AS user_employee_count,
        u.state AS user_state,
        u.setup_for_company AS user_setup_for_company,
        u.user_type AS user_user_type,
        u.public_email AS user_public_email,
        u.dim_user_id AS user_dim_user_id,
        
        -- ARR Summary data
        ms.dim_crm_account_id AS ms_dim_crm_account_id,
        ms.crm_account_name AS ms_crm_account_name,
        ms.new_logo_count AS ms_new_logo_count,
        ms.booked_net_arr AS ms_booked_net_arr
    FROM mr_issue_summary_co_create_org r
    LEFT JOIN {{ ref('dim_issue') }} i
        ON r.issue_id = i.dim_issue_id
    LEFT JOIN {{ ref('dim_merge_request') }} m
        ON r.mr_id = m.dim_merge_request_id
    LEFT JOIN {{ ref('dim_user') }} u
        ON r.author_id = u.dim_user_id
    LEFT JOIN mart_arr_summary ms
        ON r.crm_account_id = ms.dim_crm_account_id
)

SELECT *
FROM final_join