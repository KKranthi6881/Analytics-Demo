{{ simple_cte([
    ('gitlab_dotcom_project_statistic_daily_snapshot', 'gitlab_dotcom_project_statistic_daily_snapshot')
])}}


, add_col AS (

  SELECT 
    *,
    COALESCE(gitlab_dotcom_project_statistic_daily_snapshot.container_registry_size, 0) / POW(1024, 3) AS container_registry_gb_test
  FROM gitlab_dotcom_project_statistic_daily_snapshot

), final AS (

  SELECT
    snapshot_day,
    COALESCE(finance_pl_category, 'internal')         AS finance_pl,
    SUM(container_registry_gb_test)                   AS container_registry_gb,
    RATIO_TO_REPORT(SUM(container_registry_gb_test)) 
      OVER (PARTITION BY snapshot_day)                AS percent_container_registry_size
  FROM add_col
  GROUP BY
    1, 2

)

SELECT *
FROM final
