WITH gitlab_dotcom_project_statistic_daily_snapshot AS (


  SELECT 
    * EXCLUDE(build_artifacts_gb),
    COALESCE(repository_size, 0) / POW(1024, 3)   AS repo_size_gb
  FROM {{ ref('gitlab_dotcom_project_statistic_daily_snapshot') }}

), final AS (

  SELECT
    gitlab_dotcom_project_statistic_daily_snapshot.snapshot_day,
    COALESCE(gitlab_dotcom_project_statistic_daily_snapshot.finance_pl_category, 'internal')  AS finance_pl_category,
    SUM(gitlab_dotcom_project_statistic_daily_snapshot.repo_size_gb)                          AS repo_size_gb,
    RATIO_TO_REPORT(SUM(gitlab_dotcom_project_statistic_daily_snapshot.repo_size_gb)) 
      OVER (PARTITION BY gitlab_dotcom_project_statistic_daily_snapshot.snapshot_day)         AS percent_repo_size_gb
  FROM gitlab_dotcom_project_statistic_daily_snapshot
  GROUP BY
    1, 2

)

SELECT *
FROM final