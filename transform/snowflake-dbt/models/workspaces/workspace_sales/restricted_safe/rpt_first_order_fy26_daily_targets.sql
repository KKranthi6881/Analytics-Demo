{{ simple_cte([
    ('dim_date','dim_date'),
    ('sheetload_static_targets_web_direct_fy26','sheetload_static_targets_web_direct_fy26'),
    ('sheetload_smb_fy26_new_logo_targets','sheetload_smb_fy26_new_logo_targets'),
    ('fct_sales_funnel_target_pivoted','fct_sales_funnel_target_pivoted'),
    ('dim_crm_user_hierarchy','dim_crm_user_hierarchy')
]) }},

-- Transformed base tables
wd_targets AS (
    SELECT * FROM sheetload_static_targets_web_direct_fy26
),

smb_targets AS (
    SELECT
        role_level_1,
        fiscal_quarter,
        sales_qualified_source_name,
        quarterly_target_smb
    FROM sheetload_smb_fy26_new_logo_targets
),


wd_targets_fy AS (

  SELECT
    wd_targets.geo,
    dim_date.first_day_of_fiscal_year,
    SUM(wd_targets.target) AS booked_target_fy
  FROM wd_targets AS wd_targets
  LEFT JOIN dim_date
    ON wd_targets.fiscal_quarter_start_date = dim_date.date_actual
  GROUP BY 1, 2

),

-- SMB targets aggregated by fiscal year
smb_targets_fy AS (

  SELECT
    smb_targets.role_level_1 AS geo,
    smb_targets.sales_qualified_source_name,
    dim_date.first_day_of_fiscal_year,
    SUM(smb_targets.quarterly_target_smb) AS booked_target_smb_fy
  FROM smb_targets AS smb_targets
  LEFT JOIN (
    SELECT DISTINCT
      fiscal_quarter_name_fy,
      first_day_of_fiscal_year
    FROM dim_date
  ) AS dim_date
    ON smb_targets.fiscal_quarter = dim_date.fiscal_quarter_name_fy
  GROUP BY 1, 2, 3

),

wd_targets_daily_year AS (

  SELECT
    dim_date.fiscal_year,
    dim_date.date_day                         AS target_date,
    dim_date.date_id                          AS target_date_id,
    DATEADD('day', 1, target_date)            AS report_target_date,
    wd_targets_fy.geo,
    wd_targets_fy.booked_target_fy / 365      AS daily_allocated_target_year
  FROM wd_targets_fy
  INNER JOIN dim_date
    ON wd_targets_fy.first_day_of_fiscal_year = dim_date.first_day_of_fiscal_year
),

-- SMB daily targets by year
smb_targets_daily_year AS (

  SELECT
    dim_date.fiscal_year,
    dim_date.date_day                         AS target_date,
    dim_date.date_id                          AS target_date_id,
    DATEADD('day', 1, target_date)            AS report_target_date,
    smb_targets_fy.geo,
    smb_targets_fy.sales_qualified_source_name,
    smb_targets_fy.booked_target_smb_fy / 365 AS daily_allocated_target_smb_year
  FROM smb_targets_fy
  INNER JOIN dim_date
    ON smb_targets_fy.first_day_of_fiscal_year = dim_date.first_day_of_fiscal_year
),

wd_targets_fq AS (

  SELECT
    wd_targets.time_period, -- fiscal quarter name
    wd_targets.fiscal_quarter_start_date,
    wd_targets.geo,
    SUM(wd_targets.target)                         AS booked_target_fq,
    MIN(wd_targets.fiscal_quarter_start_date)      AS first_day_of_fiscal_year
  FROM wd_targets AS wd_targets
  GROUP BY 1, 2, 3
),

-- SMB targets by fiscal quarter
smb_targets_fq AS (

  SELECT
    smb_targets.fiscal_quarter AS time_period, -- fiscal quarter name
    smb_targets.role_level_1 AS geo,
    smb_targets.sales_qualified_source_name,
    SUM(smb_targets.quarterly_target_smb) AS booked_target_smb_fq
  FROM smb_targets AS smb_targets
  GROUP BY 1, 2, 3
),

wd_targets_daily_quarter AS (

  SELECT
    dim_date.fiscal_quarter_name_fy,
    dim_date.fiscal_year,
    dim_date.date_day                                                   AS target_date,
    dim_date.date_id                                                    AS target_date_id,
    DATEADD('day', 1, target_date)                                      AS report_target_date,
    wd_targets_fq.geo,

    -- name change from daily_allocated_target to daily_allocated_target_quarter
    wd_targets_fq.booked_target_fq / dim_date.days_in_fiscal_quarter_count AS daily_allocated_target_quarter
  FROM wd_targets_fq
  INNER JOIN dim_date
    ON wd_targets_fq.fiscal_quarter_start_date = dim_date.first_day_of_fiscal_quarter
),

-- SMB daily targets by quarter
smb_targets_daily_quarter AS (

  SELECT
    dim_date.fiscal_quarter_name_fy,
    dim_date.fiscal_year,
    dim_date.date_day                                                           AS target_date,
    dim_date.date_id                                                            AS target_date_id,
    DATEADD('day', 1, target_date)                                              AS report_target_date,
    smb_targets_fq.geo,
    smb_targets_fq.sales_qualified_source_name,
    smb_targets_fq.booked_target_smb_fq / dim_date.days_in_fiscal_quarter_count AS daily_allocated_target_smb_quarter
  FROM smb_targets_fq
  INNER JOIN dim_date
    ON smb_targets_fq.time_period = dim_date.fiscal_quarter_name_fy
),

wd_targets_month_flattened AS (

  SELECT
    DATEADD('month', month_offset.value, wd_targets_fq.fiscal_quarter_start_date) AS first_day_of_month,
    wd_targets_fq.time_period                                                     AS fiscal_quarter_name_fy,
    wd_targets_fq.geo,
    wd_targets_fq.booked_target_fq / 3                                            AS booked_target_month
  FROM wd_targets_fq
  CROSS JOIN (
    SELECT 0 AS value
    UNION ALL
    SELECT 1
    UNION ALL SELECT 2
  ) AS month_offset

),

-- SMB monthly targets flattened
smb_targets_month_flattened AS (

  SELECT
    DATEADD('month', month_offset.value, dim_date.first_day_of_fiscal_quarter) AS first_day_of_month,
    smb_targets_fq.time_period                                                 AS fiscal_quarter_name_fy,
    smb_targets_fq.geo,
    smb_targets_fq.sales_qualified_source_name,
    smb_targets_fq.booked_target_smb_fq / 3                                    AS booked_target_smb_month
  FROM smb_targets_fq
  INNER JOIN dim_date
    ON smb_targets_fq.time_period = dim_date.fiscal_quarter_name_fy
  CROSS JOIN (
    SELECT 0 AS value
    UNION ALL
    SELECT 1
    UNION ALL SELECT 2
  ) AS month_offset
  WHERE dim_date.day_of_fiscal_quarter = 1 -- Only get first day of each quarter to avoid duplicates

),

wd_targets_week_flattened AS (

  -- Calculate weekly target by summing daily targets for each week
  SELECT
    dim_date.first_day_of_week,
    --dim_date.fiscal_quarter_name_fy, -- not adding fiscal quarter in the group by as there are weeks that span 2 quarters
    wd_targets_daily_quarter.geo,
    SUM(wd_targets_daily_quarter.daily_allocated_target_quarter) AS booked_target_week
  FROM wd_targets_daily_quarter
  INNER JOIN dim_date
    ON wd_targets_daily_quarter.target_date = dim_date.date_day
  GROUP BY 1, 2

),

-- SMB weekly targets flattened
smb_targets_week_flattened AS (

  -- Calculate weekly SMB target by summing daily targets for each week
  SELECT
    dim_date.first_day_of_week,
    smb_targets_daily_quarter.geo,
    smb_targets_daily_quarter.sales_qualified_source_name,
    SUM(smb_targets_daily_quarter.daily_allocated_target_smb_quarter) AS booked_target_smb_week
  FROM smb_targets_daily_quarter
  INNER JOIN dim_date
    ON smb_targets_daily_quarter.target_date = dim_date.date_day
  GROUP BY 1, 2, 3

),

wd_targets_daily_month AS (

  SELECT
    wd_targets_month_flattened.first_day_of_month,
    dim_date.fiscal_quarter_name_fy,
    dim_date.fiscal_year,
    dim_date.date_day                                                          AS target_date,
    dim_date.date_id                                                           AS target_date_id,
    DATEADD('day', 1, target_date)                                             AS report_target_date,
    wd_targets_month_flattened.geo,
    -- name change from daily_allocated_target to daily_allocated_target_month
    wd_targets_month_flattened.booked_target_month / dim_date.days_in_month_count AS daily_allocated_target_month
  FROM wd_targets_month_flattened
  INNER JOIN dim_date
    ON wd_targets_month_flattened.first_day_of_month = dim_date.first_day_of_month
),

-- SMB daily targets by month
smb_targets_daily_month AS (

  SELECT
    smb_targets_month_flattened.first_day_of_month,
    dim_date.fiscal_quarter_name_fy,
    dim_date.fiscal_year,
    dim_date.date_day                                                                  AS target_date,
    dim_date.date_id                                                                   AS target_date_id,
    DATEADD('day', 1, target_date)                                                     AS report_target_date,
    smb_targets_month_flattened.geo,
    smb_targets_month_flattened.sales_qualified_source_name,
    smb_targets_month_flattened.booked_target_smb_month / dim_date.days_in_month_count AS daily_allocated_target_smb_month
  FROM smb_targets_month_flattened
  INNER JOIN dim_date
    ON smb_targets_month_flattened.first_day_of_month = dim_date.first_day_of_month
),

-- Web Direct period-to-date calculations
web_direct_period_to_date AS (

  SELECT
    scaffold.fiscal_quarter_name_fy,
    scaffold.target_date,
    dim_date.day_of_fiscal_quarter,
    dim_date.first_day_of_week,
    dim_date.first_day_of_month,
    scaffold.geo,
    'Web Direct Generated' AS sales_qualified_source_name,

    dim_date.first_day_of_fiscal_quarter AS fiscal_quarter_date,

    -- Web Direct targets
    scaffold.daily_allocated_target_quarter AS wd_daily_allocated_target_quarter,
    wd_targets_fy.booked_target_fy AS wd_booked_target_fy,
    wd_targets_fq.booked_target_fq AS wd_booked_target_fq,
    wd_targets_daily_year.daily_allocated_target_year AS wd_daily_allocated_target_year,
    wd_monthly_targets.booked_target_month AS wd_booked_target_month,
    wd_weekly_targets.booked_target_week AS wd_booked_target_week,
    wd_targets_daily_month.daily_allocated_target_month AS wd_daily_allocated_target_month,

    -- Web Direct period-to-date calculations
    SUM(COALESCE(wd_targets_daily_month.daily_allocated_target_month, 0))
      OVER (
        PARTITION BY
          dim_date.first_day_of_month,
          scaffold.geo
        ORDER BY scaffold.target_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      )                                  AS wd_mtd_target,
    SUM(COALESCE(scaffold.daily_allocated_target_quarter, 0))
      OVER (
        PARTITION BY
          scaffold.fiscal_quarter_name_fy,
          scaffold.geo
        ORDER BY scaffold.target_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      )                                  AS wd_qtd_target,
    SUM(COALESCE(wd_targets_daily_year.daily_allocated_target_year, 0))
      OVER (
        PARTITION BY
          scaffold.fiscal_year,
          scaffold.geo
        ORDER BY scaffold.target_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      )                                  AS wd_ytd_target,

    -- SMB targets (all NULL for Web Direct rows)
    NULL AS smb_daily_allocated_target_quarter,
    NULL AS smb_booked_target_fy,
    NULL AS smb_booked_target_fq,
    NULL AS smb_daily_allocated_target_year,
    NULL AS smb_booked_target_month,
    NULL AS smb_booked_target_week,
    NULL AS smb_daily_allocated_target_month,
    NULL AS smb_mtd_target,
    NULL AS smb_qtd_target,
    NULL AS smb_ytd_target

  FROM wd_targets_daily_quarter AS scaffold
  LEFT JOIN dim_date
    ON scaffold.target_date = dim_date.date_day
  LEFT JOIN wd_targets_daily_month
    ON scaffold.target_date = wd_targets_daily_month.target_date
      AND scaffold.geo = wd_targets_daily_month.geo
  LEFT JOIN wd_targets_fy
    ON scaffold.geo = wd_targets_fy.geo
      AND dim_date.first_day_of_fiscal_year = wd_targets_fy.first_day_of_fiscal_year
  LEFT JOIN wd_targets_fq
    ON scaffold.fiscal_quarter_name_fy = wd_targets_fq.time_period
      AND scaffold.geo = wd_targets_fq.geo
  LEFT JOIN wd_targets_daily_year
    ON scaffold.target_date = wd_targets_daily_year.target_date
      AND scaffold.geo = wd_targets_daily_year.geo
  LEFT JOIN wd_targets_month_flattened AS wd_monthly_targets
    ON dim_date.first_day_of_month = wd_monthly_targets.first_day_of_month
      AND scaffold.geo = wd_monthly_targets.geo
  LEFT JOIN wd_targets_week_flattened AS wd_weekly_targets
    ON dim_date.first_day_of_week = wd_weekly_targets.first_day_of_week
      AND scaffold.geo = wd_weekly_targets.geo

),

-- SMB period-to-date calculations
smb_period_to_date AS (

  SELECT
    smb_scaffold.fiscal_quarter_name_fy,
    smb_scaffold.target_date,
    dim_date.day_of_fiscal_quarter,
    dim_date.first_day_of_week,
    dim_date.first_day_of_month,
    smb_scaffold.geo,
    smb_scaffold.sales_qualified_source_name,

    dim_date.first_day_of_fiscal_quarter AS fiscal_quarter_date,

    -- Web Direct targets (all NULL for SMB rows)
    NULL AS wd_daily_allocated_target_quarter,
    NULL AS wd_booked_target_fy,
    NULL AS wd_booked_target_fq,
    NULL AS wd_daily_allocated_target_year,
    NULL AS wd_booked_target_month,
    NULL AS wd_booked_target_week,
    NULL AS wd_daily_allocated_target_month,
    NULL AS wd_mtd_target,
    NULL AS wd_qtd_target,
    NULL AS wd_ytd_target,

    -- SMB targets
    smb_scaffold.daily_allocated_target_smb_quarter AS smb_daily_allocated_target_quarter,
    smb_targets_fy.booked_target_smb_fy AS smb_booked_target_fy,
    smb_targets_fq.booked_target_smb_fq AS smb_booked_target_fq,
    smb_targets_daily_year.daily_allocated_target_smb_year AS smb_daily_allocated_target_year,
    smb_monthly_targets.booked_target_smb_month AS smb_booked_target_month,
    smb_weekly_targets.booked_target_smb_week AS smb_booked_target_week,
    smb_targets_daily_month.daily_allocated_target_smb_month AS smb_daily_allocated_target_month,

    -- SMB period-to-date calculations
    SUM(COALESCE(smb_targets_daily_month.daily_allocated_target_smb_month, 0))
      OVER (
        PARTITION BY
          dim_date.first_day_of_month,
          smb_scaffold.geo
        ORDER BY smb_scaffold.target_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      )                                  AS smb_mtd_target,
    SUM(COALESCE(smb_scaffold.daily_allocated_target_smb_quarter, 0))
      OVER (
        PARTITION BY
          smb_scaffold.fiscal_quarter_name_fy,
          smb_scaffold.geo
        ORDER BY smb_scaffold.target_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      )                                  AS smb_qtd_target,
    SUM(COALESCE(smb_targets_daily_year.daily_allocated_target_smb_year, 0))
      OVER (
        PARTITION BY
          smb_scaffold.fiscal_year,
          smb_scaffold.geo
        ORDER BY smb_scaffold.target_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      )                                  AS smb_ytd_target

  FROM smb_targets_daily_quarter AS smb_scaffold
  LEFT JOIN dim_date
    ON smb_scaffold.target_date = dim_date.date_day
  LEFT JOIN smb_targets_daily_month
    ON smb_scaffold.target_date = smb_targets_daily_month.target_date
      AND smb_scaffold.geo = smb_targets_daily_month.geo
  LEFT JOIN smb_targets_fy
    ON smb_scaffold.geo = smb_targets_fy.geo
      AND dim_date.first_day_of_fiscal_year = smb_targets_fy.first_day_of_fiscal_year
  LEFT JOIN smb_targets_fq
    ON smb_scaffold.fiscal_quarter_name_fy = smb_targets_fq.time_period
      AND smb_scaffold.geo = smb_targets_fq.geo
  LEFT JOIN smb_targets_daily_year
    ON smb_scaffold.target_date = smb_targets_daily_year.target_date
      AND smb_scaffold.geo = smb_targets_daily_year.geo
  LEFT JOIN smb_targets_month_flattened AS smb_monthly_targets
    ON dim_date.first_day_of_month = smb_monthly_targets.first_day_of_month
      AND smb_scaffold.geo = smb_monthly_targets.geo
  LEFT JOIN smb_targets_week_flattened AS smb_weekly_targets
    ON dim_date.first_day_of_week = smb_weekly_targets.first_day_of_week
      AND smb_scaffold.geo = smb_weekly_targets.geo

),

period_to_date AS (
  SELECT * FROM web_direct_period_to_date
  UNION ALL
  SELECT * FROM smb_period_to_date
),

smb_wd_final AS (
  SELECT
    period_to_date.fiscal_quarter_name_fy,
    period_to_date.target_date,
    period_to_date.day_of_fiscal_quarter,
    period_to_date.fiscal_quarter_date,
    period_to_date.first_day_of_week,
    period_to_date.geo,
    'SMB_AMER' AS role_level_2,
    period_to_date.sales_qualified_source_name,

    -- Web Direct daily targets (show every day)
    period_to_date.wd_daily_allocated_target_year,
    period_to_date.wd_daily_allocated_target_quarter,
    period_to_date.wd_daily_allocated_target_month,

    -- Web Direct period targets (only show on first day of period)
    CASE
      WHEN current_year.date_actual = current_year.first_day_of_fiscal_year
      THEN period_to_date.wd_booked_target_fy
      ELSE NULL
    END AS wd_booked_target_fy,

    CASE
      WHEN current_year.date_actual = current_year.first_day_of_fiscal_quarter
      THEN period_to_date.wd_booked_target_fq
      ELSE NULL
    END AS wd_booked_target_fq,

    CASE
      WHEN current_year.date_actual = current_year.first_day_of_month
      THEN period_to_date.wd_booked_target_month
      ELSE NULL
    END AS wd_booked_target_month,

    CASE
      WHEN current_year.date_actual = current_year.first_day_of_week
      THEN period_to_date.wd_booked_target_week
      ELSE NULL
    END AS wd_booked_target_week,

    -- Web Direct period-to-date (show every day)
    period_to_date.wd_ytd_target,
    period_to_date.wd_qtd_target,
    period_to_date.wd_mtd_target,

    -- SMB daily targets (show every day)
    period_to_date.smb_daily_allocated_target_year,
    period_to_date.smb_daily_allocated_target_quarter,
    period_to_date.smb_daily_allocated_target_month,

    -- SMB period targets (only show on first day of period)
    CASE
      WHEN current_year.date_actual = current_year.first_day_of_fiscal_year
      THEN period_to_date.smb_booked_target_fy
      ELSE NULL
    END AS smb_booked_target_fy,

    CASE
      WHEN current_year.date_actual = current_year.first_day_of_fiscal_quarter
      THEN period_to_date.smb_booked_target_fq
      ELSE NULL
    END AS smb_booked_target_fq,

    CASE
      WHEN current_year.date_actual = current_year.first_day_of_month
      THEN period_to_date.smb_booked_target_month
      ELSE NULL
    END AS smb_booked_target_month,

    CASE
      WHEN current_year.date_actual = current_year.first_day_of_week
      THEN period_to_date.smb_booked_target_week
      ELSE NULL
    END AS smb_booked_target_week,

    -- SMB period-to-date (show every day)
    period_to_date.smb_ytd_target,
    period_to_date.smb_qtd_target,
    period_to_date.smb_mtd_target,

    current_year.day_of_fiscal_year,
    current_year.fiscal_year,
    current_year.current_date_actual,
    current_year.current_first_day_of_fiscal_quarter                     AS current_fiscal_quarter_date,
    DATEADD('day', -1, current_year.current_first_day_of_fiscal_quarter) AS current_last_day_of_prior_fq,
    current_year.current_day_of_month,
    current_year.current_day_of_fiscal_quarter_normalised,
    current_year.current_day_of_fiscal_year
  FROM period_to_date
  LEFT JOIN dim_date AS current_year
    ON period_to_date.target_date = current_year.date_actual

),

aggregated_main_targets AS (
SELECT
    TARGET_DATE,
    FISCAL_QUARTER_NAME_FY,
    target.FISCAL_YEAR,
    CRM_USER_ROLE_LEVEL_1,
    CRM_USER_ROLE_LEVEL_2,
    'Sales Assisted' AS sales_qualified_source_name,
    SUM(NEW_LOGOS_DAILY_ALLOCATED_TARGET) AS NEW_LOGOS_DAILY_ALLOCATED_TARGET,
    SUM(NEW_LOGOS_MONTHLY_ALLOCATED_TARGET) AS NEW_LOGOS_MONTHLY_ALLOCATED_TARGET,
    SUM(NEW_LOGOS_QUARTERLY_ALLOCATED_TARGET) AS NEW_LOGOS_QUARTERLY_ALLOCATED_TARGET,
    SUM(NEW_LOGOS_YEARLY_ALLOCATED_TARGET) AS NEW_LOGOS_YEARLY_ALLOCATED_TARGET,
    SUM(NEW_LOGOS_MONTH_TO_DATE_ALLOCATED_TARGET) AS NEW_LOGOS_MONTH_TO_DATE_ALLOCATED_TARGET,
    SUM(NEW_LOGOS_QUARTER_TO_DATE_ALLOCATED_TARGET) AS NEW_LOGOS_QUARTER_TO_DATE_ALLOCATED_TARGET,
    SUM(NEW_LOGOS_YEAR_TO_DATE_ALLOCATED_TARGET) AS NEW_LOGOS_YEAR_TO_DATE_ALLOCATED_TARGET
FROM fct_sales_funnel_target_pivoted target
LEFT JOIN dim_crm_user_hierarchy user
ON target.DIM_CRM_USER_HIERARCHY_SK = user.DIM_CRM_USER_HIERARCHY_SK
WHERE target.FISCAL_YEAR BETWEEN 2024 AND 2027
GROUP BY 1,2,3,4,5),


unioned AS (

    SELECT
        TARGET_DATE,
        FISCAL_QUARTER_NAME_FY,
        FISCAL_YEAR,
        geo as role_level_1,
        ROLE_LEVEL_2,
        'Web Direct Generated' as sales_qualified_source_name,
        smb_daily_allocated_target_month as total_daily_allocated_target,
        smb_booked_target_month AS total_booked_target_month,
        smb_booked_target_week AS total_booked_target_week,
        smb_booked_target_fq AS total_booked_target_fq,
        smb_booked_target_fy AS total_booked_target_fy,
        smb_mtd_target AS total_mtd_target,
        smb_qtd_target AS total_qtd_target,
        smb_ytd_target AS total_ytd_target
    FROM smb_wd_final

UNION ALL

    SELECT
        TARGET_DATE,
        FISCAL_QUARTER_NAME_FY,
        FISCAL_YEAR,
        CRM_USER_ROLE_LEVEL_1,
        CRM_USER_ROLE_LEVEL_2,
        'Web Direct Generated' as sales_qualified_source_name,
        NEW_LOGOS_DAILY_ALLOCATED_TARGET,
        NEW_LOGOS_MONTHLY_ALLOCATED_TARGET,
        NULL AS total_booked_target_week, -- Weekly targets not available for main targets
        NEW_LOGOS_QUARTERLY_ALLOCATED_TARGET,
        NEW_LOGOS_YEARLY_ALLOCATED_TARGET,
        NEW_LOGOS_MONTH_TO_DATE_ALLOCATED_TARGET,
        NEW_LOGOS_QUARTER_TO_DATE_ALLOCATED_TARGET,
        NEW_LOGOS_YEAR_TO_DATE_ALLOCATED_TARGET
    FROM aggregated_main_targets)



,final AS (
SELECT unioned.*,
       dim_date_final.FIRST_DAY_OF_YEAR
FROM unioned
LEFT JOIN dim_date AS dim_date_final
ON unioned.target_date = dim_date_final.DATE_ACTUAL)

SELECT *
FROM final
