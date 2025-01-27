{{ config(
    materialized="table"
) }}

{{ simple_cte([
    ('prep_namespace_order_trial','prep_namespace_order_trial'),
    ('fct_trial','fct_trial'),
    ('mart_event_namespace_daily', 'mart_event_namespace_daily'), 
    ('mart_product_usage_paid_user_metrics_monthly','mart_product_usage_paid_user_metrics_monthly'),
    ('mart_product_usage_free_user_metrics_monthly', 'mart_product_usage_free_user_metrics_monthly'),
    ('mart_crm_task','mart_crm_task'),
    ('rpt_lead_to_revenue', 'rpt_lead_to_revenue'),
    ('mart_crm_account','mart_crm_account')
]) }}

, trial_base AS (

    SELECT
        prep_namespace_order_trial.dim_namespace_id,
        mart_event_namespace_daily.dim_crm_account_id,
        prep_namespace_order_trial.trial_type,
        prep_namespace_order_trial.trial_type_name,
        fct_trial.trial_start_date,
        fct_trial.trial_end_date,
        CASE
            WHEN mart_event_namespace_daily.group_name NOT IN ('composition_analysis','manage','source_code','static_analysis')
                AND mart_event_namespace_daily.event_date >= trial_start_date
                AND mart_event_namespace_daily.event_date <= trial_end_date
            THEN TRUE
            ELSE FALSE
        END AS is_engaged_during_trial,
        ARRAY_AGG(fct_trial.product_rate_plan_id) AS product_rate_plan_id_array
    FROM prep_namespace_order_trial
    LEFT JOIN fct_trial
        ON prep_namespace_order_trial.dim_namespace_id = fct_trial.dim_namespace_id
            AND prep_namespace_order_trial.order_start_date = fct_trial.trial_start_date
    LEFT JOIN mart_event_namespace_daily
        ON prep_namespace_order_trial.dim_namespace_id=mart_event_namespace_daily.dim_ultimate_parent_namespace_id
    WHERE fct_trial.trial_start_date >= '2024-02-01'
    {{dbt_utils.group_by(n=7)}}

), trial_final AS (

    SELECT
        trial_base.*,
        CASE
            WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%free-plan-id%'
                THEN CASE
                    WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%ultimate-saas-trial-plan-id%'
                        THEN 'Free Ultimate SaaS'
                    WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%saas-gitlab-duo-pro-trial-plan-id%'
                        THEN 'Free Duo Pro'
                    WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%saas-gitlab-duo-enterprise-trial-plan-id%'
                        THEN 'Free Duo Enterprise'
                    WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%premium-saas-trial-plan-id%'
                        THEN 'Free SaaS'
                    WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%ultimate-saas-trial-w-duo-enterprise-trial-plan-id%'
                        THEN 'Free SaaS With Duo'
                        ELSE 'Free Something'
                        END
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%ultimate-saas-trial-plan-id%'
                    THEN 'SaaS Ultimate'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%saas-gitlab-duo-pro-trial-plan-id%'
                    THEN 'SaaS Duo'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%saas-gitlab-duo-enterprise-trial-plan-id%'
                    THEN 'SaaS Duo Enterprise'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%premium-saas-trial-plan-id%'
                    THEN 'SaaS Premium'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%ultimate-saas-trial-paid-customer-w-duo-enterprise-trial-plan-id%'
                    THEN 'SaaS Ultimate with Duo Enterprise Paid'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%ultimate-saas-trial-paid-customer-plan-id%'
                    THEN 'SaaS Ultimate Paid'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%ultimate-saas-trial-w-duo-enterprise-trial-plan-id%'
                    THEN 'SaaS Ultimate with Duo Enterprise'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%2c92a0fe6145beb901614f137a0f1685%'
                    THEN 'Ultimate Self-Managed'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%2c92a0ff6145d07001614f0ca2796525%'
                    THEN 'Premium Self-Managed'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%2c92a0ff76f0d5250176f2f8c86f305a%'
                    THEN 'Ultimate SaaS'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%2c92a00d76f0d5060176f2fb0a5029ff%'
                    THEN 'Premium SaaS'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%2c92a0fc5a83f01d015aa6db83c45aac%'
                    THEN 'Gold Plan - aka Ultimate for GitLab.com'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%2c92a0fd5a840403015aa6d9ea2c46d6%'
                    THEN 'Silver Plan - aka Premium for GitLab.com'
                WHEN ARRAY_TO_STRING(product_rate_plan_id_array,',') LIKE '%2c92a0ff5a840412015aa3cde86f2ba6%'
                    THEN 'Bronze Plan - aka Starter for GitLab.com'
                    ELSE 'Not Grouped'
        CASE
        WHEN ARRAY_CONTAINS('free-plan-id'::VARCHAR, product_rate_plan_id_array)
          THEN CASE
              WHEN ARRAY_CONTAINS('ultimate-saas-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
              THEN 'Free Ultimate SaaS'
              WHEN ARRAY_CONTAINS('saas-gitlab-duo-pro-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
              THEN 'Free Duo Pro'
              WHEN ARRAY_CONTAINS('saas-gitlab-duo-enterprise-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
              THEN 'Free Duo Enterprise'
              WHEN ARRAY_CONTAINS('premium-saas-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
              THEN 'Free SaaS'
              WHEN ARRAY_CONTAINS('ultimate-saas-trial-w-duo-enterprise-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
              THEN 'Free SaaS With Duo'
              ELSE 'Free Something'
              END
          WHEN ARRAY_CONTAINS('ultimate-saas-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
            THEN 'SaaS Ultimate'
          WHEN ARRAY_CONTAINS('saas-gitlab-duo-pro-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
            THEN 'SaaS Duo'
          WHEN ARRAY_CONTAINS('saas-gitlab-duo-enterprise-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
            THEN 'SaaS Duo Enterprise'
          WHEN ARRAY_CONTAINS('premium-saas-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
            THEN 'SaaS Premium'
          WHEN ARRAY_CONTAINS('ultimate-saas-trial-paid-customer-w-duo-enterprise-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
            THEN 'SaaS Ultimate with Duo Enterprise Paid'
          WHEN ARRAY_CONTAINS('ultimate-saas-trial-paid-customer-plan-id'::VARCHAR, product_rate_plan_id_array)
            THEN 'SaaS Ultimate Paid'
          WHEN ARRAY_CONTAINS('ultimate-saas-trial-w-duo-enterprise-trial-plan-id'::VARCHAR, product_rate_plan_id_array)
            THEN 'SaaS Ultimate with Duo Enterprise'
          WHEN ARRAY_CONTAINS('2c92a0fe6145beb901614f137a0f1685'::VARCHAR, product_rate_plan_id_array)
            THEN 'Ultimate Self-Managed'
          WHEN ARRAY_CONTAINS('2c92a0ff6145d07001614f0ca2796525'::VARCHAR, product_rate_plan_id_array)
            THEN 'Premium Self-Managed'
          WHEN ARRAY_CONTAINS('2c92a0ff76f0d5250176f2f8c86f305a'::VARCHAR, product_rate_plan_id_array)
            THEN 'Ultimate SaaS'
          WHEN ARRAY_CONTAINS('2c92a00d76f0d5060176f2fb0a5029ff'::VARCHAR, product_rate_plan_id_array)
            THEN 'Premium SaaS'
          WHEN ARRAY_CONTAINS('2c92a0fc5a83f01d015aa6db83c45aac'::VARCHAR, product_rate_plan_id_array)
            THEN 'Gold Plan - aka Ultimate for GitLab.com'
          WHEN ARRAY_CONTAINS('2c92a0fd5a840403015aa6d9ea2c46d6'::VARCHAR, product_rate_plan_id_array)
            THEN 'Silver Plan - aka Premium for GitLab.com'
          WHEN ARRAY_CONTAINS('2c92a0ff5a840412015aa3cde86f2ba6'::VARCHAR, product_rate_plan_id_array)
            THEN 'Bronze Plan - aka Starter for GitLab.com'
          ELSE 'Not Grouped'
        END AS trial_type_2
    FROM trial_base

), product_usage_data AS (

    SELECT
        'Paid' AS product_user_type,
        dim_crm_account_id,
        dim_namespace_id,
        analytics_value_stream_28_days_event,
        api_fuzzing_scans_28_days_event,
        api_fuzzing_scans_all_time_event,
        billable_user_count,
        ci_builds_all_time_event,
        code_review_user_approve_mr_28_days_user,
        compliance_dashboard_view_28_days_user,
        container_scanning_scans_28_days_event,
        container_scanning_scans_all_time_event,
        coverage_fuzzing_scans_28_days_event,
        coverage_fuzzing_scans_all_time_event,
        custom_compliance_frameworks_28_days_event,
        dast_scans_28_days_event,
        dast_scans_all_time_event,
        delivery_type,
        dependency_scanning_scans_28_days_event,
        dependency_scanning_scans_all_time_event,
        deployment_type,
        deployments_28_days_user,
        duo_enterprise_billable_user_count,
        duo_pro_billable_user_count,
        environments_all_time_event,
        epics_all_time_event,
        external_status_checks_all_time_event,
        failed_deployments_28_days_event,
        feature_flags_all_time_event,
        group_saml_enabled,
        groups_all_time_event,
        hostname,
        issues_all_time_event,
        jira_issue_imports_all_time_event,
        merge_requests_28_days_user,
        merge_requests_all_time_event,
        merge_requests_approval_rules_28_days_event,
        merge_requests_created_28_days_event,
        merge_requests_created_28_days_user,
        merge_requests_security_policy_28_days_user,
        merge_requests_with_required_code_owners_28_days_user,
        ping_created_at,
        pipeline_schedules_all_time_event,
        projects_github_active_all_time_event,
        projects_imported_all_time_event,
        projects_jira_active_28_days_user,
        projects_jira_active_all_time_event,
        projects_security_policy_28_days_event,
        projects_with_packages_all_time_event,
        sast_scans_28_days_event,
        sast_scans_all_time_event,
        secret_detection_scans_28_days_event,
        secret_detection_scans_all_time_event,
        source_code_pushes_all_time_event,
        successful_deployments_28_days_event
    FROM mart_product_usage_paid_user_metrics_monthly
    WHERE ping_created_at >= '2024-02-01'
    UNION ALL
    SELECT
        'Free' AS product_user_type,
        dim_crm_account_id,
        dim_namespace_id,
        analytics_value_stream_28_days_event,
        api_fuzzing_scans_28_days_event,
        api_fuzzing_scans_all_time_event,
        NULL AS billable_user_count,
        ci_builds_all_time_event,
        code_review_user_approve_mr_28_days_user,
        compliance_dashboard_view_28_days_user,
        container_scanning_scans_28_days_event,
        container_scanning_scans_all_time_event,
        coverage_fuzzing_scans_28_days_event,
        coverage_fuzzing_scans_all_time_event,
        custom_compliance_frameworks_28_days_event,
        dast_scans_28_days_event,
        dast_scans_all_time_event,
        delivery_type,
        dependency_scanning_scans_28_days_event,
        dependency_scanning_scans_all_time_event,
        deployment_type,
        deployments_28_days_user,
        NULL AS duo_enterprise_billable_user_count,
        NULL AS duo_pro_billable_user_count,
        environments_all_time_event,
        epics_all_time_event,
        external_status_checks_all_time_event,
        failed_deployments_28_days_event,
        feature_flags_all_time_event,
        group_saml_enabled,
        NULL AS groups_all_time_event,
        hostname,
        issues_all_time_event,
        jira_issue_imports_all_time_event,
        merge_requests_28_days_user,
        merge_requests_all_time_event,
        merge_requests_approval_rules_28_days_event,
        merge_requests_created_28_days_event,
        merge_requests_created_28_days_user,
        merge_requests_security_policy_28_days_user,
        merge_requests_with_required_code_owners_28_days_user,
        ping_date,
        NULL AS pipeline_schedules_all_time_event,
        projects_github_active_all_time_event,
        projects_imported_all_time_event,
        projects_jira_active_28_days_user,
        projects_jira_active_all_time_event,
        projects_security_policy_28_days_event,
        projects_with_packages_all_time_event,
        sast_scans_28_days_event,
        sast_scans_all_time_event,
        secret_detection_scans_28_days_event,
        secret_detection_scans_all_time_event,
        source_code_pushes_all_time_event,
        successful_deployments_28_days_event
    FROM mart_product_usage_free_user_metrics_monthly
    WHERE ping_date >= '2024-02-01'

), task_base AS (

    SELECT DISTINCT
        dim_crm_account_id,
        COUNT(DISTINCT task_id) AS sa_task_count,
        MAX(task_date)::DATE AS last_account_task_date
    FROM mart_crm_task
    WHERE sa_activity_type IS NOT NULL
      AND task_date >= '2024-02-01'
    GROUP BY 1

)

    SELECT
        CONCAT('https://gitlab.lightning.force.com/lightning/r/Account/',rpt_lead_to_revenue.dim_crm_account_id,'/view') AS sfdc_account_url,
        product_usage_data.dim_namespace_id,
        product_usage_data.ping_created_at,
        mart_crm_account.crm_account_owner,
        mart_crm_account.crm_account_owner_area,
        mart_crm_account.crm_account_owner_geo,
        mart_crm_account.crm_account_owner_region,
        mart_crm_account.crm_account_owner_user_segment,
        trial_final.trial_type,
        trial_final.trial_type_2 AS trial_type_grouped,
        trial_final.trial_type_name,
        trial_final.trial_start_date,
        trial_final.trial_end_date,
        product_usage_data.product_user_type,
        product_usage_data.analytics_value_stream_28_days_event,
        product_usage_data.api_fuzzing_scans_28_days_event,
        product_usage_data.api_fuzzing_scans_all_time_event,
        product_usage_data.billable_user_count,
        product_usage_data.ci_builds_all_time_event,
        product_usage_data.code_review_user_approve_mr_28_days_user,
        product_usage_data.compliance_dashboard_view_28_days_user,
        product_usage_data.container_scanning_scans_28_days_event,
        product_usage_data.container_scanning_scans_all_time_event,
        product_usage_data.coverage_fuzzing_scans_28_days_event,
        product_usage_data.coverage_fuzzing_scans_all_time_event,
        product_usage_data.custom_compliance_frameworks_28_days_event,
        product_usage_data.dast_scans_28_days_event,
        product_usage_data.dast_scans_all_time_event,
        product_usage_data.delivery_type,
        product_usage_data.dependency_scanning_scans_28_days_event,
        product_usage_data.dependency_scanning_scans_all_time_event,
        product_usage_data.deployment_type,
        product_usage_data.deployments_28_days_user,
        product_usage_data.duo_enterprise_billable_user_count,
        product_usage_data.duo_pro_billable_user_count,
        product_usage_data.environments_all_time_event,
        product_usage_data.epics_all_time_event,
        product_usage_data.external_status_checks_all_time_event,
        product_usage_data.failed_deployments_28_days_event,
        product_usage_data.feature_flags_all_time_event,
        product_usage_data.group_saml_enabled,
        product_usage_data.groups_all_time_event,
        product_usage_data.hostname,
        product_usage_data.issues_all_time_event,
        product_usage_data.jira_issue_imports_all_time_event,
        product_usage_data.merge_requests_28_days_user,
        product_usage_data.merge_requests_all_time_event,
        product_usage_data.merge_requests_approval_rules_28_days_event,
        product_usage_data.merge_requests_created_28_days_event,
        product_usage_data.merge_requests_created_28_days_user,
        product_usage_data.merge_requests_security_policy_28_days_user,
        product_usage_data.merge_requests_with_required_code_owners_28_days_user,
        product_usage_data.pipeline_schedules_all_time_event,
        product_usage_data.projects_github_active_all_time_event,
        product_usage_data.projects_imported_all_time_event,
        product_usage_data.projects_jira_active_28_days_user,
        product_usage_data.projects_jira_active_all_time_event,
        product_usage_data.projects_security_policy_28_days_event,
        product_usage_data.projects_with_packages_all_time_event,
        product_usage_data.sast_scans_28_days_event,
        product_usage_data.sast_scans_all_time_event,
        product_usage_data.secret_detection_scans_28_days_event,
        product_usage_data.secret_detection_scans_all_time_event,
        product_usage_data.source_code_pushes_all_time_event,
        product_usage_data.successful_deployments_28_days_event,
        trial_final.is_engaged_during_trial,
        task_base.sa_task_count,
        task_base.last_account_task_date,
        CASE
            WHEN trial_final.trial_start_date <= CURRENT_DATE
                AND trial_final.trial_end_date > CURRENT_DATE
            THEN TRUE
            ELSE FALSE
        END AS is_still_in_trial,
        CASE
            WHEN trial_final.trial_end_date <= CURRENT_DATE
            THEN TRUE
            ELSE FALSE
        END AS is_finished_trial
    FROM rpt_lead_to_revenue
    LEFT JOIN trial_final
        ON rpt_lead_to_revenue.dim_crm_account_id=trial_final.dim_crm_account_id
    LEFT JOIN task_base
        ON rpt_lead_to_revenue.dim_crm_account_id=task_base.dim_crm_account_id
    LEFT JOIN product_usage_data
        ON rpt_lead_to_revenue.dim_crm_account_id=product_usage_data.dim_crm_account_id
    LEFT JOIN mart_crm_account
        ON rpt_lead_to_revenue.dim_crm_account_id=mart_crm_account.dim_crm_account_id
    WHERE trial_final.trial_start_date IS NOT NULL
    -- {{dbt_utils.group_by(n=66)}}