{{ simple_cte([
    ('gitlab_dotcom_project_statistic_daily_snapshot', 'gitlab_dotcom_project_statistic_daily_snapshot')
])}}


, final AS (

  SELECT
    gitlab_dotcom_project_statistic_daily_snapshot.snapshot_day,
    COALESCE(gitlab_dotcom_project_statistic_daily_snapshot.finance_pl_category, 'internal')  AS finance_pl_category,
    SUM(gitlab_dotcom_project_statistic_daily_snapshot.build_artifacts_gb)                    AS build_artifacts_gb,
    RATIO_TO_REPORT(SUM(gitlab_dotcom_project_statistic_daily_snapshot.build_artifacts_gb)) 
      OVER (PARTITION BY gitlab_dotcom_project_statistic_daily_snapshot.snapshot_day)         AS percent_build_artifacts_size
  FROM gitlab_dotcom_project_statistic_daily_snapshot
  GROUP BY
    1, 2

)

SELECT *
FROM final