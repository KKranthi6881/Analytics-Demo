{{ config({
        "materialized": "table",
        "tags": ["product", "mnpi_exception"]
    })
}}

    WITH internal_runner_data AS (

        SELECT 
            DATE_TRUNC('day', ci_build_started_at) as reporting_day,
            mart_ci_runner.dim_project_id, 
            dim_project.project_name,
            mart_ci_runner.dim_rummer_id,
            dim_ci_runner.ci_runner_machine_type,
            COUNT(DISTINCT dim_ci_pipeline_id) as count_of_pipelines,
            COUNT(DISTINCT dim_ci_build_id) as count_of_builds, 
            ZEROIFNULL(SUM(ci_build_duration_in_s) / 60) as ci_job_minutes
        FROM {{ ref('mart_ci_runner_activity') }} as mart_ci_runner
        --- joining to dim_ci_runner for runner info
        INNER JOIN {{ ref('dim_ci_runner') }}
            ON dim_ci_runner.dim_ci_runner_id = mart_ci_runner.dim_ci_runner_id
        --- joining on dim_project for project_name
        INNER JOIN {{ ref('dim_project') }}
            ON mart_ci_runner.dim_project_id = dim_project.dim_project_id
        --- filtering for internal namespaces
        WHERE mart_ci_runner.namespace_is_internal = TRUE
            --- filtering for only shared runners
            AND ci_runner_type_summary = 'shared'
            AND reporting_month IS NOT NULL
        GROUP BY ALL

    ) 

    SELECT 
        *
    FROM internal_runner_data

{{ dbt_audit(
    created_by="@nhervas",
    updated_by="@nhervas",
    created_date="2025-08-12",
    updated_date="2025-08-12"
) }}
