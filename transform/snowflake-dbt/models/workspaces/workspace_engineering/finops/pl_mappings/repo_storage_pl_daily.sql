{{ simple_cte([
    ('gitlab_dotcom_project_statistic_daily_snapshot', 'gitlab_dotcom_project_statistic_daily_snapshot')
])}}

, add_col AS (

  SELECT 
    *,
    COALESCE(gitlab_dotcom_project_statistic_daily_snapshot.repository_size, 0) / POW(1024, 3) AS repo_size_gb_test
  FROM gitlab_dotcom_project_statistic_daily_snapshot

), final AS (

  SELECT
    snapshot_day,
    COALESCE(finance_pl_category, 'internal')   AS finance_pl,
    SUM(repo_size_gb_test)                      AS repo_size_gb,
    RATIO_TO_REPORT(SUM(repo_size_gb_test)) 
      OVER (PARTITION BY snapshot_day)          AS percent_repo_size_gb
  FROM add_col
  GROUP BY
    1, 2

)

SELECT *
FROM final
