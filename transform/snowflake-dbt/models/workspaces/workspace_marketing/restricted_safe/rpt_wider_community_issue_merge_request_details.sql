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
-- REFERENCES (All source tables)
-- ============================================================

WITH ref_catalog_resources AS (
    SELECT * FROM {{ ref('gitlab_dotcom_catalog_resources') }}
),

ref_dim_merge_request AS (
    SELECT * FROM {{ ref('dim_merge_request') }}
),

ref_dim_user AS (
    SELECT * FROM {{ ref('dim_user') }}
),

ref_team_member_history AS (
    SELECT * FROM {{ ref('team_member_history') }}
),

ref_dim_issue AS (
    SELECT * FROM {{ ref('dim_issue') }}
),

ref_sheetload_gitlab_contributing_organizations AS (
    SELECT * FROM {{ ref('sheetload_gitlab_contributing_organizations') }}
),

ref_sheetload_cocreate_status_pipeline_source AS (
    SELECT * FROM {{ ref('sheetload_cocreate_status_pipeline_source') }}
),

ref_engineering_merge_requests AS (
    SELECT * FROM {{ ref('engineering_merge_requests') }}
),

ref_dim_project AS (
    SELECT * FROM {{ ref('dim_project') }}
),

ref_mart_crm_opportunity AS (
    SELECT * FROM {{ ref('mart_crm_opportunity') }}
),

-- ============================================================
-- 1. CI/CD PROJECTS & MERGE REQUESTS
-- ============================================================

cicd_projects AS (
    SELECT DISTINCT 
        project_id                      AS project_id,
        latest_released_at::DATE        AS release_date,
        state                           AS state,
        name                            AS cicd_user_name,
        description                     AS description,
        visibility_level                AS visibility_level
    FROM ref_catalog_resources
    WHERE state = 1 
      AND visibility_level = 20  -- public only
),

ci_cd_mrs AS (
    SELECT
        dmr.merge_request_id                                                                            AS merge_request_id,
        dmr.merge_request_iid                                                                           AS merge_request_internal_id,
        dmr.merge_request_state                                                                         AS merge_request_state,
        dmr.merge_request_title                                                                         AS merge_request_title,
        dmr.merge_request_description                                                                   AS merge_request_description,
        du.user_name                                                                                    AS user_name,
        dmr.merged_at                                                                                   AS merged_at,
        dmr.labels                                                                                      AS labels,
        dmr.is_part_of_product                                                                          AS is_part_of_product,
        du.user_id                                                                                      AS author_id,
        cicd.project_id                                                                                 AS project_id,
        cicd.release_date                                                                               AS release_date,
        cicd.state                                                                                      AS state,
        cicd.cicd_user_name                                                                             AS cicd_user_name,
        cicd.description                                                                                AS description,
        cicd.visibility_level                                                                           AS visibility_level,
        ROW_NUMBER() OVER (PARTITION BY dmr.merge_request_id ORDER BY dmr.merged_at DESC)               AS merge_request_order,
        ARRAY_TO_STRING(REGEXP_SUBSTR_ALL(dmr.masked_label_title, 'group::([^,]+)', 1, 1, 'e'), ', ')   AS group_name
    FROM ref_dim_merge_request dmr
    INNER JOIN cicd_projects cicd
        ON dmr.dim_project_sk = cicd.project_id
    LEFT JOIN ref_dim_user du
        ON dmr.dim_user_author_sk = du.dim_user_sk
    WHERE dmr.merge_request_state = 'merged' 
      AND cicd.visibility_level = 20
    QUALIFY merge_request_order = 1
    ORDER BY merged_at DESC, cicd.project_id, dmr.merge_request_id
),

cicd_mr AS (
    SELECT
        merged_at                   AS merged_at,
        author_id                   AS author_id,
        merge_request_id            AS merge_request_id,
        merge_request_state         AS merge_request_state,
        merge_request_title         AS merge_request_title,
        merge_request_description   AS merge_request_description,
        is_part_of_product          AS is_part_of_product,
        group_name                  AS group_name
    FROM ci_cd_mrs
    WHERE user_name NOT LIKE 'project_%_bot_%'
      AND user_name NOT IN ('leetickett', 'TickettEnterprises')
      AND user_name NOT IN (
          SELECT DISTINCT 
              USER_ID                 AS user_id
          FROM ref_team_member_history
      )
),

-- ============================================================
-- 2. CI/CD ISSUES
-- ============================================================

cicd_projects_issues AS (
    SELECT DISTINCT 
        cicd.project_id                     AS project_id,
        cicd.latest_released_at::DATE       AS release_date,
        dmr.issue_id                        AS issue_id,
        cicd.state                          AS state,
        cicd.name                           AS cicd_user_name,
        cicd.description                    AS description,
        cicd.visibility_level               AS visibility_level
    FROM ref_catalog_resources cicd
    LEFT JOIN ref_dim_issue dmr
        ON dmr.dim_project_sk = cicd.project_id
    WHERE cicd.state = 1 
      AND cicd.visibility_level = 20
    ORDER BY release_date DESC
),

-- ============================================================
-- 3. CONTRIBUTING ORGANIZATION USERS
-- ============================================================

contributing_org_users AS (
    SELECT
        TRIM(user_names.value)      AS contributor_username,
        contributor_organization    AS contributor_organization,
        sfdc_account_id             AS crm_account_id
    FROM ref_sheetload_gitlab_contributing_organizations,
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
        c.contributor_username      AS contributor_username,
        c.contributor_organization  AS contributor_organization,
        c.crm_account_id            AS crm_account_id,
        u.user_id                   AS user_id
    FROM contributing_org_users c
    LEFT JOIN ref_dim_user u
        ON u.user_name = c.contributor_username
    WHERE u.user_id IS NOT NULL
),

-- ============================================================
-- 4. COCREATE ACCOUNTS
-- ============================================================

cocreate_accounts AS (
    SELECT DISTINCT 
        crm_account_id              AS crm_account_id
    FROM ref_sheetload_cocreate_status_pipeline_source
),

-- ============================================================
-- 5. PRODUCT COMMUNITY CONTRIBUTION MRs
-- ============================================================

product_community_contribution_mrs AS (
    SELECT 
        dmr.merge_request_id                                                                            AS merge_request_id,
        dmr.merge_request_iid                                                                           AS merge_request_internal_id,
        dmr.merge_request_state                                                                         AS merge_request_state,
        dmr.merge_request_title                                                                         AS merge_request_title,
        dmr.merge_request_description                                                                   AS merge_request_description,
        dmr.author_id                                                                                   AS author_id,
        dmr.merged_at                                                                                   AS merged_at,
        dmr.created_at                                                                                  AS created_at,
        dmr.updated_at                                                                                  AS updated_at,
        dmr.section_label                                                                               AS section,
        dmr.stage_label                                                                                 AS team,
        dmr.group_label                                                                                 AS org_group_name,
        DATE_TRUNC('month', dmr.merged_at)                                                              AS merge_month,
        dmr.labels                                                                                      AS label_array,
        dmr.masked_label_title                                                                          AS masked_label_title,
        du.user_name                                                                                    AS user_name,
        CASE
            WHEN dmr.merge_request_state = 'closed' THEN COALESCE(dmr.updated_at, CURRENT_DATE)
            WHEN dmr.merge_request_state = 'merged' THEN COALESCE(dmr.merged_at, CURRENT_DATE)
            ELSE CURRENT_DATE
        END                                                                                             AS last_date_reported,
        DATEDIFF('day', dmr.created_at, last_date_reported)                                            AS mr_age,
        TRUE                                                                                            AS is_part_of_product,
        ARRAY_TO_STRING(REGEXP_SUBSTR_ALL(dmr.masked_label_title, 'group::([^,]+)', 1, 1, 'e'), ', ') AS group_name
    FROM ref_engineering_merge_requests dmr
    LEFT JOIN ref_dim_user du
        ON dmr.author_id = du.dim_user_id
    WHERE ARRAY_CONTAINS('community contribution'::VARIANT, dmr.labels)
),

product_community_contribution_mrs_all AS (
    SELECT 
        dmr.merge_request_id                                                                            AS merge_request_id,
        dmr.merge_request_iid                                                                           AS merge_request_internal_id,
        dmr.merge_request_state                                                                         AS merge_request_state,
        dmr.merge_request_title                                                                         AS merge_request_title,
        dmr.merge_request_description                                                                   AS merge_request_description,
        dmr.merged_at                                                                                   AS merged_at,
        dmr.created_at                                                                                  AS created_at,
        dmr.updated_at                                                                                  AS updated_at,
        dmr.masked_label_title                                                                          AS masked_label_title,
        DATE_TRUNC('month', dmr.merged_at)                                                              AS merge_month,
        dmr.labels                                                                                      AS label_array,
        dmr.is_part_of_product                                                                          AS is_part_of_product,
        du.dim_user_id                                                                                  AS author_id,
        du.user_name                                                                                    AS user_name,
        closed_user.user_name                                                                           AS closed_user,
        CASE
            WHEN dmr.merge_request_state = 'closed' THEN COALESCE(dmr.updated_at, CURRENT_DATE)
            WHEN dmr.merge_request_state = 'merged' THEN COALESCE(dmr.merged_at, CURRENT_DATE)
            ELSE CURRENT_DATE
        END                                                                                             AS last_date_reported,
        DATEDIFF('day', dmr.created_at, last_date_reported)                                             AS mr_age,
        ARRAY_TO_STRING(REGEXP_SUBSTR_ALL(dmr.masked_label_title, 'group::([^,]+)', 1, 1, 'e'), ', ')   AS group_name
    FROM ref_dim_merge_request dmr
    LEFT JOIN ref_dim_user du
        ON dmr.dim_user_author_sk = du.dim_user_sk
    LEFT JOIN ref_dim_user closed_user
        ON NVL(dmr.dim_user_merged_by_sk, dmr.dim_user_latest_closed_by_sk) = closed_user.dim_user_sk
    LEFT JOIN ref_dim_project dp
        ON dmr.dim_project_sk = dp.dim_project_sk
    WHERE ARRAY_CONTAINS('community contribution'::VARIANT, dmr.labels)
      AND dp.visibility_level != 'private'
),

community_mr_authors AS (
    SELECT
        COALESCE(mrs.merged_at, mrs.created_at)                                                         AS merged_at,
        mrs.author_id                                                                                   AS author_id,
        mrs.merge_request_id                                                                            AS merge_request_id,
        mrs.merge_request_state                                                                         AS merge_request_state,
        mrs.merge_request_title                                                                         AS merge_request_title,
        mrs.merge_request_description                                                                   AS merge_request_description,
        mrs.is_part_of_product                                                                          AS is_part_of_product,
        mrs.masked_label_title                                                                          AS masked_label_title,
        ARRAY_TO_STRING(REGEXP_SUBSTR_ALL(mrs.masked_label_title, 'group::([^,]+)', 1, 1, 'e'), ', ') AS group_name
    FROM product_community_contribution_mrs mrs
),

community_mr_authors_all AS (
    SELECT
        COALESCE(mrs.merged_at, mrs.created_at)                                                         AS merged_at,
        mrs.author_id                                                                                   AS author_id,
        mrs.merge_request_id                                                                            AS merge_request_id,
        mrs.merge_request_state                                                                         AS merge_request_state,
        mrs.merge_request_title                                                                         AS merge_request_title,
        mrs.merge_request_description                                                                   AS merge_request_description,
        mrs.is_part_of_product                                                                          AS is_part_of_product,
        mrs.masked_label_title                                                                          AS masked_label_title,
        ARRAY_TO_STRING(REGEXP_SUBSTR_ALL(mrs.masked_label_title, 'group::([^,]+)', 1, 1, 'e'), ', ')   AS group_name
    FROM product_community_contribution_mrs_all mrs
),

-- ============================================================
-- 6. MERGE REQUEST SUMMARY (All Sources)
-- ============================================================

mr_summary AS (
    SELECT 
        'Merge Request'             AS type,
        'cicd'                      AS mr_type,
        merged_at                   AS merged_at,
        author_id                   AS author_id,
        merge_request_id            AS merge_request_id,
        merge_request_state         AS merge_request_state,
        merge_request_title         AS merge_request_title,
        merge_request_description   AS merge_request_description,
        is_part_of_product          AS is_part_of_product,
        group_name                  AS group_name
    FROM cicd_mr
    
    UNION ALL
    
    SELECT 
        'Merge Request'             AS type,
        'application'               AS mr_type,
        merged_at                   AS merged_at,
        author_id                   AS author_id,
        merge_request_id            AS merge_request_id,
        merge_request_state         AS merge_request_state,
        merge_request_title         AS merge_request_title,
        merge_request_description   AS merge_request_description,
        is_part_of_product          AS is_part_of_product,
        group_name                  AS group_name
    FROM community_mr_authors
    
    UNION ALL
    
    SELECT 
        'Merge Request'                                                                                 AS type,
        'company'                                                                                       AS mr_type,
        mrs_all.merged_at                                                                               AS merged_at,
        mrs_all.author_id                                                                               AS author_id,
        mrs_all.merge_request_id                                                                        AS merge_request_id,
        mrs_all.merge_request_state                                                                     AS merge_request_state,
        mrs_all.merge_request_title                                                                     AS merge_request_title,
        mrs_all.merge_request_description                                                               AS merge_request_description,
        mrs_all.is_part_of_product                                                                      AS is_part_of_product,
        mrs_all.group_name                                                                              AS group_name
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
        'Issue'                                                                                         AS type,
        ''                                                                                              AS mr_type,
        i.issue_closed_at                                                                               AS closed_at,
        created_user.dim_user_id                                                                        AS author_id,
        i.dim_issue_id                                                                                  AS issue_id,
        i.issue_state                                                                                   AS merge_request_state,
        i.issue_title                                                                                   AS issue_title,
        i.issue_description                                                                             AS issue_description,
        i.is_part_of_product                                                                            AS is_part_of_product,
        ARRAY_TO_STRING(REGEXP_SUBSTR_ALL(i.masked_label_title, 'group::([^,]+)', 1, 1, 'e'), ', ')     AS group_name
    FROM ref_dim_issue i
    LEFT JOIN ref_dim_user created_user
        ON i.dim_user_author_sk = created_user.dim_user_sk
    LEFT JOIN contributing_org_users_with_id org
        ON created_user.user_id = org.user_id
    LEFT JOIN cicd_projects_issues cicd_issue
        ON i.dim_issue_id = cicd_issue.issue_id
    LEFT JOIN cocreate_accounts cocreate
        ON org.crm_account_id = cocreate.crm_account_id
    WHERE i.is_part_of_product = TRUE
      AND (ARRAY_CONTAINS('community contribution'::VARIANT, i.labels) = TRUE
           OR cicd_issue.issue_id IS NOT NULL)
),

-- ============================================================
-- 8. COMBINED MR + ISSUE SUMMARY
-- ============================================================

mr_issue_summary AS (
    SELECT 
        type                        AS type,
        mr_type                     AS mr_type,
        merged_at                   AS merged_at,
        author_id                   AS author_id,
        merge_request_id            AS merge_request_id,
        merge_request_state         AS merge_request_state,
        merge_request_title         AS merge_request_title,
        merge_request_description   AS merge_request_description,
        is_part_of_product          AS is_part_of_product,
        group_name                  AS group_name
    FROM mr_summary
    
    UNION ALL
    
    SELECT 
        type                        AS type,
        mr_type                     AS mr_type,
        closed_at                   AS merged_at,
        author_id                   AS author_id,
        issue_id                    AS merge_request_id,
        merge_request_state         AS merge_request_state,
        issue_title                 AS merge_request_title,
        issue_description           AS merge_request_description,
        is_part_of_product          AS is_part_of_product,
        group_name                  AS group_name
    FROM issue_summary
),

-- ============================================================
-- 9. CO-CREATE ORGANIZATION DATA
-- ============================================================

mr_issue_summary_co_create_org AS (
    SELECT
        s.type                                                  AS type,
        s.mr_type                                               AS mr_type,
        s.merged_at                                             AS merged_at,
        s.author_id                                             AS author_id,
        s.merge_request_id                                      AS merge_request_id,
        s.merge_request_state                                   AS merge_request_state,
        s.merge_request_title                                   AS merge_request_title,
        s.merge_request_description                             AS merge_request_description,
        s.is_part_of_product                                    AS is_part_of_product,
        s.group_name                                            AS group_name,
        CASE WHEN s.type = 'Merge Request' 
             THEN s.merge_request_id END                        AS mr_id,
        CASE WHEN s.type = 'Issue' 
             THEN s.merge_request_id END                        AS issue_id,
        u.crm_account_id                                        AS crm_account_id,
        CASE WHEN c.crm_account_id IS NOT NULL 
             THEN 'Yes' END                                     AS is_cocreate_account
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
        o.dim_crm_account_id                                    AS dim_crm_account_id,
        o.crm_account_name                                      AS crm_account_name,
        SUM(o.new_logo_count)                                   AS new_logo_count,
        SUM(o.booked_net_arr)                                   AS booked_net_arr
    FROM ref_mart_crm_opportunity o
    GROUP BY 
        o.dim_crm_account_id,
        o.crm_account_name
),

-- ============================================================
-- 11. FINAL SELECT WITH ALL DIMENSIONS
-- ============================================================

final_join AS (
    SELECT 
        -- Core contribution data
        r.type                                                  AS contribution_type,
        r.mr_type                                               AS contribution_mr_type,
        r.merged_at                                             AS contribution_merged_at,
        r.author_id                                             AS contribution_author_id,
        r.merge_request_id                                      AS contribution_merge_request_id,
        r.merge_request_state                                   AS contribution_merge_request_state,
        r.merge_request_title                                   AS contribution_merge_request_title,
        r.merge_request_description                             AS contribution_merge_request_description,
        r.is_part_of_product                                    AS contribution_is_part_of_product,
        r.group_name                                            AS contribution_group_name,
        r.mr_id                                                 AS contribution_mr_id,
        r.issue_id                                              AS contribution_issue_id,
        r.crm_account_id                                        AS contribution_crm_account_id,
        r.is_cocreate_account                                   AS contribution_is_cocreate_account,
        
        -- Issue attributes
        i.dim_issue_sk                                          AS issue_dim_issue_sk,
        i.dim_issue_id                                          AS issue_dim_issue_id,
        i.issue_id                                              AS issue_issue_id,
        i.issue_internal_id                                     AS issue_internal_id,
        i.issue_title                                           AS issue_title,
        i.issue_description                                     AS issue_description,
        i.issue_state                                           AS issue_state,
        i.issue_state_id                                        AS issue_state_id,
        i.issue_type                                            AS issue_type,
        i.severity                                              AS issue_severity,
        i.priority                                              AS issue_priority,
        i.weight                                                AS issue_weight,
        i.relative_position                                     AS issue_relative_position,
        i.time_estimate                                         AS issue_time_estimate,
        i.upvote_count                                          AS issue_upvote_count,
        i.lock_version                                          AS issue_lock_version,
        i.due_date                                              AS issue_due_date,
        i.created_at                                            AS issue_created_at,
        i.updated_at                                            AS issue_updated_at,
        i.issue_closed_at                                       AS issue_closed_at,
        i.issue_last_edited_at                                  AS issue_last_edited_at,
        i.first_mentioned_in_commit_at                          AS issue_first_mentioned_in_commit_at,
        i.first_associated_with_milestone_at                    AS issue_first_associated_with_milestone_at,
        i.first_added_to_board_at                               AS issue_first_added_to_board_at,
        i.first_weight_set_at                                   AS issue_first_weight_set_at,
        i.is_deleted_updated_at                                 AS issue_is_deleted_updated_at,
        i.dim_epic_sk                                           AS issue_dim_epic_sk,
        i.dim_namespace_sk                                      AS issue_dim_namespace_sk,
        i.dim_project_sk                                        AS issue_dim_project_sk,
        i.dim_milestone_sk                                      AS issue_dim_milestone_sk,
        i.dim_user_author_sk                                    AS issue_dim_user_author_sk,
        i.dim_user_updated_by_sk                                AS issue_dim_user_updated_by_sk,
        i.dim_user_closed_by_sk                                 AS issue_dim_user_closed_by_sk,
        i.dim_user_last_edited_by_sk                            AS issue_dim_user_last_edited_by_sk,
        i.dim_plan_sk_at_creation                               AS issue_dim_plan_sk_at_creation,
        i.sprint_id                                             AS issue_sprint_id,
        i.milestone_title                                       AS issue_milestone_title,
        i.milestone_due_date                                    AS issue_milestone_due_date,
        i.ultimate_parent_namespace_id                          AS issue_ultimate_parent_namespace_id,
        i.service_desk_reply_to                                 AS issue_service_desk_reply_to,
        i.moved_to_id                                           AS issue_moved_to_id,
        i.duplicated_to_id                                      AS issue_duplicated_to_id,
        i.is_deleted                                            AS issue_is_deleted,
        i.is_security_issue                                     AS issue_is_security_issue,
        i.is_confidential                                       AS issue_is_confidential,
        i.is_internal_issue                                     AS issue_is_internal_issue,
        i.has_discussion_locked                                 AS issue_has_discussion_locked,
        i.is_part_of_product                                    AS issue_is_part_of_product,
        i.is_included_in_engineering_metrics                    AS issue_is_included_in_engineering_metrics,
        i.is_community_contributor_related                      AS issue_is_community_contributor_related,
        i.labels                                                AS issue_labels,
        i.masked_label_title                                    AS issue_masked_label_title,
        i.issue_url                                             AS issue_url,
        i.created_by                                            AS issue_created_by,
        i.updated_by                                            AS issue_updated_by,
        i.created_date_id                                       AS issue_created_date_id,
        i.dbt_created_at                                        AS issue_dbt_created_at,
        i.dbt_updated_at                                        AS issue_dbt_updated_at,
        i.model_created_date                                    AS issue_model_created_date,
        i.model_updated_date                                    AS issue_model_updated_date,
        
        -- Merge request attributes
        m.dim_merge_request_sk                                  AS mr_dim_merge_request_sk,
        m.dim_merge_request_id                                  AS mr_dim_merge_request_id,
        m.merge_request_id                                      AS mr_merge_request_id,
        m.merge_request_internal_id                             AS mr_merge_request_internal_id,
        m.merge_request_title                                   AS mr_merge_request_title,
        m.merge_request_description                             AS mr_merge_request_description,
        m.merge_request_state                                   AS mr_merge_request_state,
        m.merge_request_status                                  AS mr_merge_request_status,
        m.dim_project_sk                                        AS mr_dim_project_sk,
        m.dim_project_sk_target                                 AS mr_dim_project_sk_target,
        m.dim_namespace_sk                                      AS mr_dim_namespace_sk,
        m.dim_milestone_sk                                      AS mr_dim_milestone_sk,
        m.dim_user_author_sk                                    AS mr_dim_user_author_sk,
        m.dim_user_last_edited_by_sk                            AS mr_dim_user_last_edited_by_sk,
        m.dim_user_merged_by_sk                                 AS mr_dim_user_merged_by_sk,
        m.dim_user_latest_closed_by_sk                          AS mr_dim_user_latest_closed_by_sk,
        m.dim_ci_pipeline_sk_head                               AS mr_dim_ci_pipeline_sk_head,
        m.dim_plan_sk_at_creation                               AS mr_dim_plan_sk_at_creation,
        m.latest_merge_request_diff_id                          AS mr_latest_merge_request_diff_id,
        m.ultimate_parent_namespace_id                          AS mr_ultimate_parent_namespace_id,
        m.is_merge_to_master                                    AS mr_is_merge_to_master,
        m.merge_error                                           AS mr_merge_error,
        m.approvals_before_merge                                AS mr_approvals_before_merge,
        m.lock_version                                          AS mr_lock_version,
        m.time_estimate                                         AS mr_time_estimate,
        m.does_merge_when_pipeline_succeeds                     AS mr_does_merge_when_pipeline_succeeds,
        m.does_squash                                           AS mr_does_squash,
        m.is_discussion_locked                                  AS mr_is_discussion_locked,
        m.does_allow_maintainer_to_push                         AS mr_does_allow_maintainer_to_push,
        m.is_community_contributor_related                      AS mr_is_community_contributor_related,
        m.is_included_in_engineering_metrics                    AS mr_is_included_in_engineering_metrics,
        m.is_part_of_product                                    AS mr_is_part_of_product,
        m.namespace_is_internal                                 AS mr_namespace_is_internal,
        m.created_at                                            AS mr_created_at,
        m.updated_at                                            AS mr_updated_at,
        m.merged_at                                             AS mr_merged_at,
        m.merge_request_last_edited_at                          AS mr_merge_request_last_edited_at,
        m.first_comment_at                                      AS mr_first_comment_at,
        m.first_commit_at                                       AS mr_first_commit_at,
        m.labels                                                AS mr_labels,
        m.masked_label_title                                    AS mr_masked_label_title,
        
        -- User attributes
        u.dim_user_sk                                           AS user_dim_user_sk,
        u.dim_user_id                                           AS user_dim_user_id,
        u.user_id                                               AS user_user_id,
        u.user_name                                             AS user_user_name,
        u.users_name                                            AS user_users_name,
        u.email                                                 AS user_email,
        u.public_email                                          AS user_public_email,
        u.state                                                 AS user_state,
        u.user_type                                             AS user_user_type,
        u.user_type_id                                          AS user_user_type_id,
        u.is_bot                                                AS user_is_bot,
        u.is_admin                                              AS user_is_admin,
        u.is_auditor                                            AS user_is_auditor,
        u.is_blocked_user                                       AS user_is_blocked_user,
        u.is_external_user                                      AS user_is_external_user,
        u.user_locked                                           AS user_user_locked,
        u.job_title                                             AS user_job_title,
        u.role                                                  AS user_role,
        u.country                                               AS user_country,
        u.timezone                                              AS user_timezone,
        u.preferred_language                                    AS user_preferred_language,
        u.color_scheme                                          AS user_color_scheme,
        u.color_mode                                            AS user_color_mode,
        u.theme                                                 AS user_theme,
        u.layout                                                AS user_layout,
        u.dashboard                                             AS user_dashboard,
        u.project_view                                          AS user_project_view,
        u.group_view                                            AS user_group_view,
        u.text_editor_type                                      AS user_text_editor_type,
        u.created_at                                            AS user_created_at,
        u.updated_at                                            AS user_updated_at,
        u.locked_at                                             AS user_locked_at,
        u.current_sign_in_at                                    AS user_current_sign_in_at,
        u.last_sign_in_at                                       AS user_last_sign_in_at,
        u.remember_created_at                                   AS user_remember_created_at,
        u.last_activity_date                                    AS user_last_activity_date,
        u.last_sign_in_date                                     AS user_last_sign_in_date,
        u.sign_in_count                                         AS user_sign_in_count,
        u.account_age                                           AS user_account_age,
        u.account_age_cohort                                    AS user_account_age_cohort,
        u.days_from_account_creation_to_last_activity           AS user_days_from_account_creation_to_last_activity,
        u.email_domain                                          AS user_email_domain,
        u.email_domain_classification                           AS user_email_domain_classification,
        u.public_email_domain                                   AS user_public_email_domain,
        u.public_email_domain_classification                    AS user_public_email_domain_classification,
        u.commit_email_domain                                   AS user_commit_email_domain,
        u.commit_email_domain_classification                    AS user_commit_email_domain_classification,
        u.notification_email_domain                             AS user_notification_email_domain,
        u.notification_email_domain_classification              AS user_notification_email_domain_classification,
        u.identity_provider                                     AS user_identity_provider,
        u.jobs_to_be_done                                       AS user_jobs_to_be_done,
        u.registration_objective                                AS user_registration_objective,
        u.for_business_use                                      AS user_for_business_use,
        u.setup_for_company                                     AS user_setup_for_company,
        u.employee_count                                        AS user_employee_count,
        u.it_job_title_hierarchy                                AS user_it_job_title_hierarchy,
        u.is_notified_of_own_activity                           AS user_is_notified_of_own_activity,
        u.include_private_contributions                         AS user_include_private_contributions,
        u.is_private_profile                                    AS user_is_private_profile,
        u.has_create_team_permissions                           AS user_has_create_team_permissions,
        u.has_create_group_permissions                          AS user_has_create_group_permissions,
        u.has_hide_project_limit_enabled                        AS user_has_hide_project_limit_enabled,
        u.has_hide_no_password_enabled                          AS user_has_hide_no_password_enabled,
        u.has_hide_no_ssh_key_enabled                           AS user_has_hide_no_ssh_key_enabled,
        u.early_access_program_participant                      AS user_early_access_program_participant,
        u.is_valuable_signup                                    AS user_is_valuable_signup,
        u.highest_paid_subscription_plan_id                     AS user_highest_paid_subscription_plan_id,
        u.created_by_id                                         AS user_created_by_id,
        u.created_by                                            AS user_created_by,
        u.updated_by                                            AS user_updated_by,
        u.dbt_created_at                                        AS user_dbt_created_at,
        u.dbt_updated_at                                        AS user_dbt_updated_at,
        u.model_created_date                                    AS user_model_created_date,
        u.model_updated_date                                    AS user_model_updated_date,
        
        -- ARR Summary data
        ms.dim_crm_account_id                                   AS arr_dim_crm_account_id,
        ms.crm_account_name                                     AS arr_crm_account_name,
        ms.new_logo_count                                       AS arr_new_logo_count,
        ms.booked_net_arr                                       AS arr_booked_net_arr
        
    FROM mr_issue_summary_co_create_org r
    LEFT JOIN ref_dim_issue i
        ON r.issue_id = i.dim_issue_id
    LEFT JOIN ref_dim_merge_request m
        ON r.mr_id = m.dim_merge_request_id
    LEFT JOIN ref_dim_user u
        ON r.author_id = u.dim_user_id
    LEFT JOIN mart_arr_summary ms
        ON r.crm_account_id = ms.dim_crm_account_id
)

SELECT *
FROM final_join
