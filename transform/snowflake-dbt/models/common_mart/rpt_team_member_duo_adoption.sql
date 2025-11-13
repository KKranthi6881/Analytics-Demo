{{ config(
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('dim_date_data', 'dim_date'),
    ('fct_team_member_history_data', 'fct_team_member_history'),
    ('fct_team_member_org_history_data', 'fct_team_member_org_history'),
    ('cost_center', 'dim_cost_center'),
    ('fct_team_member_job_history_data', 'fct_team_member_job_history'),
    ('staffing_history_approved_source_data', 'staffing_history_approved_source'),
    ('sup_hierarchy', 'dim_current_hierarchy'),
    ('blended_absence_source_data', 'blended_absence_source'),
    ('dim_user_snapshot_data', 'dim_user_snapshot'),
    ('user_team_member_map', 'map_team_member_user'),
    ('gitlab_dotcom_duo_workflows_workflows_source_data', 'gitlab_dotcom_duo_workflows_workflows_source'),
    ('gitlab_dotcom_ai_usage_events_source_data', 'gitlab_dotcom_ai_usage_events_source'),
    ('mart_event_user_daily_data', 'mart_event_user_daily')
    ])

}},

{% set duo_start_date = '2025-05-01' %}

dates AS (

  SELECT 
    date_actual
  FROM dim_date_data
  WHERE date_actual BETWEEN '{{ duo_start_date }}' AND CURRENT_DATE

),

team_member_history AS (

  SELECT
    employee_id,
    hire_rank_asc,
    hire_date,
    last_date
  FROM fct_team_member_history_data
  WHERE last_date >= '{{ duo_start_date }}'

),

org_history AS (

  SELECT *
  FROM fct_team_member_org_history_data
  WHERE valid_to >= '{{ duo_start_date }}'

),

job_history AS (

  SELECT *
  FROM fct_team_member_job_history_data
  WHERE valid_to >= '{{ duo_start_date }}'

),

staff_history AS (

  SELECT
    *,
    LAG(effective_date, 1, TO_DATE('2099-01-01', 'YYYY-MM-DD')) 
      OVER (PARTITION BY employee_id ORDER BY effective_date DESC, date_time_initiated DESC) AS next_effective_date
  FROM staffing_history_approved_source_data

),

absence AS (

  SELECT DISTINCT
    employee_id,
    time_off_date,
    TRUE AS is_time_off_date
  FROM blended_absence_source_data

),

users AS (

  SELECT *
  FROM dim_user_snapshot_data
  WHERE TRY_TO_DATE(last_activity_date) IS NOT NULL
    AND last_activity_date != 'Unknown'

),

user_activity AS (

  SELECT DISTINCT
    dim_user_id,
    last_activity_date
  FROM users

),

user_team_member AS (

  SELECT
    user_activity.dim_user_id,
    user_activity.last_activity_date,
    user_team_member_map.employee_id
  FROM user_activity
  INNER JOIN user_team_member_map
    ON user_activity.dim_user_id = user_team_member_map.user_id

),

workflow_activity AS (

  SELECT
    gitlab_dotcom_duo_workflows_workflows_source_data.user_id,
    user_team_member_map.employee_id,
    DATE_TRUNC('day', gitlab_dotcom_duo_workflows_workflows_source_data.created_at)::DATE       AS event_date,
    ARRAY_UNIQUE_AGG(gitlab_dotcom_duo_workflows_workflows_source_data.duo_workflow_definition) AS workflow_definitions,
    ARRAY_UNIQUE_AGG(gitlab_dotcom_duo_workflows_workflows_source_data.project_id)              AS project_ids,
    COUNT(gitlab_dotcom_duo_workflows_workflows_source_data.duo_workflow_id)                    AS workflow_counts
  FROM gitlab_dotcom_duo_workflows_workflows_source_data
  INNER JOIN user_team_member_map
    ON gitlab_dotcom_duo_workflows_workflows_source_data.user_id = user_team_member_map.user_id
  GROUP BY 1, 2, 3

),

ai_activity AS (

  SELECT
    gitlab_dotcom_ai_usage_events_source_data.user_id,
    user_team_member_map.employee_id,
    DATE_TRUNC('day', gitlab_dotcom_ai_usage_events_source_data.event_at)::DATE AS event_date,
    ARRAY_UNIQUE_AGG(gitlab_dotcom_ai_usage_events_source_data.ai_usage_event)  AS events,
    ARRAY_UNIQUE_AGG(gitlab_dotcom_ai_usage_events_source_data.namespace_id)    AS namespace_ids,
    COUNT(gitlab_dotcom_ai_usage_events_source_data.ai_usage_event_id)          AS counts
  FROM gitlab_dotcom_ai_usage_events_source_data
  INNER JOIN user_team_member_map
    ON gitlab_dotcom_ai_usage_events_source_data.user_id = user_team_member_map.user_id
  -- code_suggestion_accepted_in_ide, code_suggestion_rejected_in_ide, agent_platform_session_created, agent_platform_session_started, agent_platform_session_resumed 
  -- event enum at https://gitlab.com/gitlab-org/gitlab/-/blob/017388152b1df331571603724b4839fdf55dd235/ee/lib/gitlab/tracking/ai_tracking.rb
  WHERE gitlab_dotcom_ai_usage_events_source_data.ai_usage_event IN (3, 4, 8, 9, 22) 
  GROUP BY 1, 2, 3

),

team_member_activity AS (

  SELECT DISTINCT
    mart_event_user_daily_data.dim_user_id,
    user_team_member_map.employee_id,
    mart_event_user_daily_data.event_date
  FROM mart_event_user_daily_data
  INNER JOIN user_team_member_map
    ON mart_event_user_daily_data.dim_user_id = user_team_member_map.user_id

),

-- The team member consolidated fct creates a day grain team member table that lets us know if the team member was 
-- at work for a given day and what part of the org they were a part of on a given day
consolidated_fct_team_member AS (

  SELECT
    team_member_history.employee_id,
    team_member_history.hire_date,
    dates.date_actual,
    org_history.department_id,
    cost_center.modified_division                                                                                        AS division,
    cost_center.modified_department                                                                                      AS department,
    job_history.job_role,
    job_history.job_title,
    job_history.job_family,
    job_history.job_specialty_single,
    staff_history.team_id_current                                                                                        AS team_id,
    staff_history.team_workday_id_current                                                                                AS team_workday_id,
    staff_history.country_current,
    COALESCE(sup_hierarchy.lvl_3_team_manager_name, '--')                                                                AS lvl_3_team_manager_name,
    COALESCE(sup_hierarchy.lvl_4_team_manager_name, '--')                                                                AS lvl_4_team_manager_name,
    COALESCE(sup_hierarchy.lvl_5_team_manager_name, '--')                                                                AS lvl_5_team_manager_name,
    COALESCE(sup_hierarchy.lvl_6_team_manager_name, '--')                                                                AS lvl_6_team_manager_name,
    COALESCE(sup_hierarchy.lvl_7_team_manager_name, '--')                                                                AS lvl_7_team_manager_name,
    COALESCE(sup_hierarchy.lvl_8_team_manager_name, '--')                                                                AS lvl_8_team_manager_name,
    COALESCE(absence.is_time_off_date, FALSE)                                                                            AS is_time_off_date 
  FROM dates
  LEFT JOIN team_member_history
    ON dates.date_actual >= team_member_history.hire_date
      AND dates.date_actual <= team_member_history.last_date
  LEFT JOIN org_history
    ON team_member_history.employee_id = org_history.employee_id
      AND team_member_history.hire_rank_asc = org_history.hire_rank
      AND dates.date_actual BETWEEN org_history.valid_from AND org_history.valid_to
  LEFT JOIN cost_center
    ON org_history.department_id = cost_center.department_id
  LEFT JOIN job_history
    ON team_member_history.employee_id = job_history.employee_id
      AND team_member_history.hire_rank_asc = job_history.hire_rank
      AND dates.date_actual BETWEEN job_history.valid_from AND job_history.valid_to
  LEFT JOIN staff_history
    ON team_member_history.employee_id = staff_history.employee_id
      AND dates.date_actual >= staff_history.effective_date
      AND dates.date_actual < staff_history.next_effective_date
      AND dates.date_actual >= '2022-06-16'
  LEFT JOIN absence
    ON team_member_history.employee_id = absence.employee_id
      AND dates.date_actual = absence.time_off_date
  LEFT JOIN sup_hierarchy
    ON staff_history.team_workday_id_current = sup_hierarchy.team_dim_id
  

),

final AS (

  SELECT
    consolidated_fct_team_member.*,
    -- engineer definition provided by Darva Satcher, ment to target individual contributor engineers in the Engineering division
    IFF(
      (CONTAINS(consolidated_fct_team_member.job_family,'Engineering') OR CONTAINS(consolidated_fct_team_member.job_family, 'Machine Learning'))
      AND consolidated_fct_team_member.lvl_3_team_manager_name = 'Sabrina Farmer'
      AND consolidated_fct_team_member.job_role = 'Individual Contributor'
      , TRUE, FALSE
    )                                                                                                                    AS is_engineer,
    IFF(consolidated_fct_team_member.country_current IN ('Netherlands', 'Germany'), TRUE, FALSE)                         AS is_work_council,
    IFF(user_team_member.employee_id IS NOT NULL, TRUE, FALSE)                                                           AS has_gitlab_activity,
    IFF(workflow_activity.user_id IS NOT NULL, TRUE, FALSE)                                                              AS has_workflow_activity,
    IFF(ai_activity.user_id IS NOT NULL, TRUE, FALSE)                                                                    AS has_ai_activity,
    IFF(team_member_activity.dim_user_id IS NOT NULL, TRUE, FALSE)                                                       AS has_team_member_activity
  FROM consolidated_fct_team_member
  LEFT JOIN user_team_member
    ON consolidated_fct_team_member.employee_id = user_team_member.employee_id
      AND consolidated_fct_team_member.date_actual = user_team_member.last_activity_date
  LEFT JOIN workflow_activity
    ON consolidated_fct_team_member.employee_id = workflow_activity.employee_id
      AND consolidated_fct_team_member.date_actual = workflow_activity.event_date
  LEFT JOIN ai_activity
    ON consolidated_fct_team_member.employee_id = ai_activity.employee_id
      AND consolidated_fct_team_member.date_actual = ai_activity.event_date
  LEFT JOIN team_member_activity
    ON consolidated_fct_team_member.employee_id = team_member_activity.employee_id
      AND consolidated_fct_team_member.date_actual = team_member_activity.event_date
)

SELECT *
FROM final
