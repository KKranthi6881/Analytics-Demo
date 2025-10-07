{{ config({
  "materialized": "table",
  "tags": ["product", "mnpi_exception"]
})
}}

{{ simple_cte([
    ('mart_ci_runner', 'mart_ci_runner_activity'),
    ('dim_ci_runner', 'dim_ci_runner'),
    ('dim_project', 'dim_project')
]) }},

internal_runner_activity AS (

  SELECT 
    DATE_TRUNC('day', mart_ci_runner.ci_build_started_at)         AS reporting_day,
    mart_ci_runner.dim_project_id, 
    dim_project.project_name,
    mart_ci_runner.dim_ci_runner_id,
    dim_ci_runner.ci_runner_machine_type,
    dim_ci_runner.cost_factor,
    COUNT(DISTINCT mart_ci_runner.dim_ci_pipeline_id)             AS count_of_pipelines,
    COUNT(DISTINCT mart_ci_runner.dim_ci_build_id)                AS count_of_builds, 
    ZEROIFNULL(SUM(mart_ci_runner.ci_build_duration_in_s) / 60)   AS ci_job_minutes
  FROM mart_ci_runner
  -- Joining to dim_ci_runner for runner info
  INNER JOIN dim_ci_runner
    ON dim_ci_runner.dim_ci_runner_id = mart_ci_runner.dim_ci_runner_id
  -- Joining on dim_project for project_name
  INNER JOIN dim_project
    ON mart_ci_runner.dim_project_id = dim_project.dim_project_id
  -- Filtering for internal namespaces
  WHERE mart_ci_runner.namespace_is_internal = TRUE
    -- Filtering for only shared runners
    AND dim_ci_runner.ci_runner_type_summary = 'shared'
    AND reporting_day IS NOT NULL
  GROUP BY 1, 2, 3, 4, 5, 6

)

SELECT *
FROM internal_runner_activity