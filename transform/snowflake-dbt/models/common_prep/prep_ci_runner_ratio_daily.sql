WITH ci_minutes AS (

  SELECT
    DATE_TRUNC('day', prep_ci_build.started_at)::DATE AS reporting_day,

    CASE
      WHEN plan_name_modified LIKE '%trial%' THEN 'free'
      WHEN (plan_name_modified = 'ultimate' AND prep_namespace.namespace_is_internal = FALSE) THEN 'paid'
      WHEN (plan_name_modified = 'ultimate' AND prep_namespace.namespace_is_internal = TRUE) THEN 'internal'
      WHEN plan_name_modified = 'premium' THEN 'paid'
      WHEN plan_name_modified = 'default' THEN 'free'
      WHEN plan_title = 'Bronze' THEN 'paid'
      WHEN plan_title = 'Open Source Program' THEN 'free'
      WHEN plan_title = 'Free' THEN 'free'
      ELSE plan_title
    END                                                                                       AS finance_pl_category,
    CASE
      WHEN ci_runner_type_summary = 'shared' THEN 'Shared Runners'
      ELSE 'Self-Managed Runners'
    END                                                                                       AS runner_type,
    CASE
      WHEN LOWER(ci_runner_description) LIKE '%-_.saas-linux-medium-amd64-gpu%' 
        THEN '%-_.saas-linux-medium-amd64-gpu'
      WHEN LOWER(ci_runner_description) LIKE '%-_.saas-linux-large-amd64-gpu%' 
        THEN '%-_.saas-linux-large-amd64-gpu'
      WHEN LOWER(ci_runner_description) LIKE '%-_.saas-linux-medium-amd64%' 
        THEN '%-_.saas-linux-medium-amd64'
      WHEN LOWER(ci_runner_description) LIKE '%-_.saas-linux-large-amd64%' 
        THEN '%-_.saas-linux-large-amd64'
      WHEN LOWER(ci_runner_description) LIKE '%.saas-linux-small-amd64%' 
        THEN '%.saas-linux-small-amd64'
      WHEN LOWER(ci_runner_description) LIKE '%.saas-linux-xlarge-amd64%' 
        THEN '%.saas-linux-xlarge-amd64'
      WHEN LOWER(ci_runner_description) LIKE '%.saas-linux-2xlarge-amd64%' 
        THEN '%.saas-linux-2xlarge-amd64'
      WHEN LOWER(ci_runner_description) LIKE 'macos shared%' 
        OR LOWER(ci_runner_description) LIKE '%.saas-macos-medium-m1.runners-manager%' 
        THEN 'macos shared runners'
      ELSE ci_runner_manager
    END                                                                                       AS ci_runner_manager,
    CASE
        WHEN prep_namespace.namespace_is_internal = TRUE
          THEN TRUE
        WHEN prep_ci_runner.ci_runner_type = 1
          THEN TRUE
        ELSE FALSE
      END                                                                                     AS is_paid_by_gitlab,
    SUM(DATEDIFF('minutes', prep_ci_build.started_at,prep_ci_build.finished_at))              AS ci_build_minutes

  FROM {{ ref('prep_ci_build') }}
  INNER JOIN {{ ref('prep_ci_runner') }}
    ON prep_ci_build.dim_ci_runner_id = prep_ci_runner.dim_ci_runner_id
  INNER JOIN {{ ref('prep_namespace') }}
    ON prep_ci_build.dim_namespace_id = prep_namespace.dim_namespace_id
  INNER JOIN {{ ref('prep_gitlab_dotcom_plan') }}
    ON prep_ci_build.dim_plan_id = prep_gitlab_dotcom_plan.dim_plan_id
  WHERE DATE_TRUNC('month', prep_ci_build.started_at) >= '2023-02-01' -- FY23 start date for data recency and accuracy purposes
    AND prep_ci_build.finished_at IS NOT NULL
    AND namespace_creator_is_blocked = FALSE
  {{ dbt_utils.group_by(n=5) }}

), mapped AS (

  SELECT
    reporting_day,
    CASE
      WHEN runner_type = 'Self-Managed Runners' 
        AND ci_runner_manager = 'private-runner-mgr' 
        THEN '6 - private internal runners'
      WHEN runner_type = 'Self-Managed Runners' 
        AND is_paid_by_gitlab = TRUE 
        THEN '6 - private internal runners'
      WHEN runner_type = 'Shared Runners' AND ci_runner_manager = 'shared-gitlab-org-runner-mgr' 
        THEN '1 - shared gitlab org runners'
      WHEN ci_runner_manager LIKE '%gpu%' 
        AND runner_type = 'Shared Runners' 
          AND ci_runner_manager = '%-_.saas-linux-medium-amd64-gpu' 
        THEN '8 - shared saas runners gpu - medium'
      WHEN ci_runner_manager LIKE '%gpu%' 
        AND runner_type = 'Shared Runners' 
          AND ci_runner_manager = '%-_.saas-linux-large-amd64-gpu' 
        THEN '9 - shared saas runners gpu - large'
      WHEN runner_type = 'Shared Runners' 
        AND ci_runner_manager = '%.saas-linux-small-amd64' 
        THEN '2 - shared saas runners - small'
      WHEN runner_type = 'Shared Runners' 
        AND ci_runner_manager = '%-_.saas-linux-medium-amd64' 
        THEN '3 - shared saas runners - medium'
      WHEN runner_type = 'Shared Runners' 
        AND ci_runner_manager = '%-_.saas-linux-large-amd64' 
        THEN '4 - shared saas runners - large'
      WHEN runner_type = 'Shared Runners' 
        AND ci_runner_manager = '%.saas-linux-xlarge-amd64' 
        THEN '10 - shared saas runners - xlarge'
      WHEN runner_type = 'Shared Runners' 
        AND ci_runner_manager = '%.saas-linux-2xlarge-amd64' 
        THEN '11 - shared saas runners - 2xlarge'
      WHEN runner_type = 'Shared Runners' 
        AND ci_runner_manager = 'macos shared runners' 
        THEN '5 - shared saas macos runners'
      WHEN runner_type = 'Shared Runners' 
        AND ci_runner_manager = 'windows-runner-mgr' 
        THEN '7 - shared saas windows runners'
    END                                                                                   AS mapping,
    finance_pl_category,
    SUM(ci_build_minutes)                                                                 AS ci_build_minutes
  FROM ci_minutes
  WHERE mapping IS NOT NULL
  {{ dbt_utils.group_by(n=3)}}

)

SELECT 
  reporting_day,
  mapping,
  finance_pl_category,
  CASE
    WHEN mapping = '1 - shared gitlab org runners' 
      THEN SUM(ci_build_minutes) 
    WHEN mapping = '2 - shared saas runners - small' 
      THEN SUM(ci_build_minutes) 
    WHEN mapping = '3 - shared saas runners - medium' 
      THEN SUM(ci_build_minutes) * 2
    WHEN mapping = '4 - shared saas runners - large' 
      THEN SUM(ci_build_minutes) * 3
    WHEN mapping = '5 - shared saas macos runners' 
      THEN SUM(ci_build_minutes) * 6
    WHEN mapping = '6 - private internal runners' 
      THEN SUM(ci_build_minutes) 
    WHEN mapping = '7 - shared saas windows runners' 
      THEN SUM(ci_build_minutes)
    WHEN mapping = '8 - shared saas runners gpu - medium' 
      THEN SUM(ci_build_minutes) * 7
    WHEN mapping = '10 - shared saas runners - xlarge' 
      THEN SUM(ci_build_minutes) * 6
    WHEN mapping = '11 - shared saas runners - 2xlarge' 
      THEN SUM(ci_build_minutes) * 12
  END                                                                                   AS total_ci_minutes,
  RATIO_TO_REPORT(total_ci_minutes) OVER(PARTITION BY reporting_day, mapping)           AS pct_ci_minutes
FROM mapped
{{ dbt_utils.group_by(n=3)}}
