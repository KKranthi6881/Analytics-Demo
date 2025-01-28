{{ config(
    materialized="table"
) }}

{{ simple_cte([
    ('prep_event_all','prep_event_all'),
    ('prep_namespace','prep_namespace'),
    ('namespace_segmentation_scores', 'namespace_segmentation_scores'), 
    ('mart_crm_account','mart_crm_account'),
    ('prep_namespace_order_trial', 'prep_namespace_order_trial'),
    ('fct_trial','fct_trial'),
    ('mart_event_namespace_daily', 'mart_event_namespace_daily'),
    ('sfdc_account_snapshots_source','sfdc_account_snapshots_source'),
    ('prep_member_accepted_invites', 'prep_member_accepted_invites'),
    ('dim_namespace_hist', 'dim_namespace_hist'),
    ('mart_event_namespace_daily', 'mart_event_namespace_daily')
]) }}

, prep_event_all_base AS (

  SELECT *
  FROM prep_event_all
  WHERE event_created_at <= DATEADD('days',14,namespace_created_at)

), trial_base AS (

    SELECT
        prep_namespace_order_trial.dim_namespace_id,
        mart_event_namespace_daily.dim_crm_account_id,
        prep_namespace_order_trial.trial_type_name,
        fct_trial.user_id,
        fct_trial.trial_start_date,
        fct_trial.trial_end_date,
        ARRAY_AGG(fct_trial.product_rate_plan_id) AS product_rate_plan_id_array
    FROM prep_namespace_order_trial
    LEFT JOIN fct_trial
        ON prep_namespace_order_trial.dim_namespace_id = fct_trial.dim_namespace_id
            AND prep_namespace_order_trial.order_start_date = fct_trial.trial_start_date
    LEFT JOIN mart_event_namespace_daily
        ON prep_namespace_order_trial.dim_namespace_id=mart_event_namespace_daily.dim_ultimate_parent_namespace_id
    GROUP BY ALL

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
            END AS trial_type,
            sfdc_account_snapshots_source.account_type,
            'Trial' AS event_name
    FROM trial_base
    LEFT JOIN sfdc_account_snapshots_source
        ON trial_base.trial_start_date BETWEEN sfdc_account_snapshots_source.dbt_valid_from AND sfdc_account_snapshots_source.dbt_valid_to
            AND trial_base.dim_crm_account_id=sfdc_account_snapshots_source.account_id

), namespace_invites AS (

    SELECT DISTINCT
        'Namespace Invite' AS event_name,
        prep_member_accepted_invites.dim_member_id,
        prep_member_accepted_invites.dim_namespace_id,
        prep_member_accepted_invites.dim_user_id,
        prep_member_accepted_invites.created_at,
        dim_namespace_hist.namespace_type
    FROM prep_member_accepted_invites
    LEFT JOIN dim_namespace_hist
        ON prep_member_accepted_invites.dim_namespace_id=dim_namespace_hist.dim_namespace_id
            AND prep_member_accepted_invites.created_at BETWEEN dim_namespace_hist.valid_from AND dim_namespace_hist.valid_to

), second_member_added_base AS (

    SELECT
        parent_id,
        event_created_at,
        namespace_created_at,
        event_id,
        dim_user_id,
        ROW_NUMBER() OVER (PARTITION BY parent_id ORDER BY event_created_at) AS user_count_row
    FROM prep_event_all_base
    WHERE event_name = 'accept_invite'
    GROUP BY 1,2,3,4,5

), second_member_added AS (

    SELECT
        '2nd User Added' AS event_name,
        parent_id,
        event_created_at,
        namespace_created_at,
        event_id,
        dim_user_id
    FROM second_member_added_base
    WHERE user_count_row = '2'
        
    
), product_usage_metrics AS (

    SELECT DISTINCT
        'Epic Note Creation' AS event_name,
        event_created_at,
        namespace_created_at,
        parent_id,
        event_id,
        dim_user_id
    FROM prep_event_all_base
    WHERE event_name = 'epic_notes'
    UNION ALL
    SELECT DISTINCT
        'MR Creation' AS event_name,
        event_created_at,
        namespace_created_at,
        parent_id,
        event_id,
        dim_user_id
    FROM prep_event_all_base
    WHERE event_name = 'merge_request_creation'
    UNION ALL
    SELECT DISTINCT
        'MR Note Creation' AS event_name,
        event_created_at,
        namespace_created_at,
        parent_id,
        event_id,
        dim_user_id
    FROM prep_event_all_base
    WHERE event_name = 'merge_request_note_creation'
    UNION ALL
    SELECT DISTINCT
        'Issue Note Creation' AS event_name,
        event_created_at,
        namespace_created_at,
        parent_id,
        event_id,
        dim_user_id
    FROM prep_event_all_base
    WHERE event_name = 'issue_note_creation'
    UNION ALL
    SELECT DISTINCT
        'To Do Creation' AS event_name,
        event_created_at,
        namespace_created_at,
        parent_id,
        event_id,
        dim_user_id
    FROM prep_event_all_base
    WHERE event_name = 'todos'
    UNION ALL
    SELECT DISTINCT
        'CI Pipe Creation' AS event_name,
        event_created_at,
        namespace_created_at,
        parent_id,
        event_id,
        dim_user_id
    FROM prep_event_all_base
    WHERE event_name = 'successful_ci_pipeline_creation'
    UNION ALL
    SELECT DISTINCT
        'Other CI Build Creation' AS event_name,
        event_created_at,
        namespace_created_at,
        parent_id,
        event_id,
        dim_user_id
    FROM prep_event_all_base
    WHERE event_name = 'other_ci_build_creation'

), combined AS (

  SELECT
      trial_final.event_name,
      trial_final.dim_namespace_id,
      prep_namespace.namespace_type,
      trial_final.user_id AS dim_user_id,
      trial_final.dim_crm_account_id,
      trial_final.account_type AS crm_account_type,
      trial_final.trial_start_date AS event_date,
      trial_final.trial_end_date,
      trial_final.trial_type,
      trial_final.trial_type_name
  FROM trial_final
  LEFT JOIN prep_namespace
      ON trial_final.dim_namespace_id=prep_namespace.dim_namespace_id
  UNION ALL
  SELECT
      namespace_invites.event_name,
      namespace_invites.dim_namespace_id,
      namespace_invites.namespace_type,
      namespace_invites.dim_user_id,
      namespace_segmentation_scores.dim_crm_account_id,
      mart_crm_account.crm_account_type,
      namespace_invites.created_at,
      NULL AS trial_end_date,
      NULL AS trial_type,
      NULL AS trial_type_name
  FROM namespace_invites
  LEFT JOIN namespace_segmentation_scores
      ON namespace_invites.dim_namespace_id=namespace_segmentation_scores.dim_namespace_id
  LEFT JOIN mart_crm_account
      ON namespace_segmentation_scores.dim_crm_account_id=mart_crm_account.dim_crm_account_id
  UNION ALL
  SELECT
      second_member_added.event_name,
      prep_namespace.dim_namespace_id,
      prep_namespace.namespace_type,
      second_member_added.dim_user_id,
      namespace_segmentation_scores.dim_crm_account_id,
      mart_crm_account.crm_account_type,
      second_member_added.event_created_at,
      NULL AS trial_end_date,
      NULL AS trial_type,
      NULL AS trial_type_name
  FROM second_member_added
  LEFT JOIN prep_namespace
      ON second_member_added.parent_id=prep_namespace.ultimate_parent_namespace_id
          AND second_member_added.namespace_created_at=prep_namespace.created_at
  LEFT JOIN namespace_segmentation_scores
      ON prep_namespace.dim_namespace_id=namespace_segmentation_scores.dim_namespace_id
  LEFT JOIN mart_crm_account
      ON namespace_segmentation_scores.dim_crm_account_id=mart_crm_account.dim_crm_account_id
  UNION ALL
  SELECT
      product_usage_metrics.event_name,
      prep_namespace.dim_namespace_id,
      prep_namespace.namespace_type,
      product_usage_metrics.dim_user_id,
      namespace_segmentation_scores.dim_crm_account_id,
      mart_crm_account.crm_account_type,
      product_usage_metrics.event_created_at,
      NULL AS trial_end_date,
      NULL AS trial_type,
      NULL AS trial_type_name
  FROM product_usage_metrics
  LEFT JOIN prep_namespace
      ON product_usage_metrics.parent_id=prep_namespace.ultimate_parent_namespace_id
          AND product_usage_metrics.namespace_created_at=prep_namespace.created_at
  LEFT JOIN namespace_segmentation_scores
      ON prep_namespace.dim_namespace_id=namespace_segmentation_scores.dim_namespace_id
  LEFT JOIN mart_crm_account
      ON namespace_segmentation_scores.dim_crm_account_id=mart_crm_account.dim_crm_account_id

), final AS (

  SELECT
    event_name,
    dim_namespace_id::INTEGER AS dim_namespace_id,
    namespace_type,
    dim_user_id,
    dim_crm_account_id,
    crm_account_type,
    event_date::DATE AS event_date,
    trial_end_date,
    trial_type_name,
    trial_type
  FROM combined

)

SELECT *
FROM final