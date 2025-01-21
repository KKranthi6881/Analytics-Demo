{{ simple_cte([
    ('gitlab_dotcom_project_statistic_daily_snapshot', 'gitlab_dotcom_project_statistic_daily_snapshot')
])}}


, final AS (

  SELECT
    gitlab_dotcom_project_statistic_daily_snapshot.snapshot_day,
    COALESCE(gitlab_dotcom_project_statistic_daily_snapshot.finance_pl_category, 'internal')                AS finance_pl,
    SUM(COALESCE(gitlab_dotcom_project_statistic_daily_snapshot.container_registry_size, 0) / POW(1024, 3)) AS container_registry_gb,
    RATIO_TO_REPORT(SUM(COALESCE(gitlab_dotcom_project_statistic_daily_snapshot.container_registry_size, 0) / POW(1024, 3))) 
      OVER (PARTITION BY gitlab_dotcom_project_statistic_daily_snapshot.snapshot_day)                       AS percent_container_registry_size
  FROM gitlab_dotcom_project_statistic_daily_snapshot
  GROUP BY
    1, 2

)

SELECT *
FROM final
