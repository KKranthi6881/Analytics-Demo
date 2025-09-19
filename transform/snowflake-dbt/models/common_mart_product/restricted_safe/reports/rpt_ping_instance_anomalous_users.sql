{% set corrected_user_count_threshold = 100 %}

{{ simple_cte([
    ('mart_ping_instance', 'mart_ping_instance')
]) }},

ping_instance_users_with_history AS (
  SELECT
    mart_ping_instance.ping_created_date_month,
    mart_ping_instance.dim_ping_instance_id,
    mart_ping_instance.dim_instance_id,
    mart_ping_instance.host_name,
    mart_ping_instance.dim_installation_id,
    mart_ping_instance.ping_deployment_type,

    -- Corrected user count
    CASE WHEN mart_ping_instance.instance_user_count < mart_ping_instance.umau_value THEN mart_ping_instance.umau_value
      ELSE mart_ping_instance.instance_user_count
    END                                                                                                                  AS corrected_user_count,

    -- Store original UMAU for reference  
    mart_ping_instance.umau_value                                                                                        AS original_umau_value,

    CASE
      WHEN mart_ping_instance.umau_value < 0 THEN 0
      WHEN mart_ping_instance.umau_value = 0 AND corrected_user_count > {{ corrected_user_count_threshold }} THEN 1  -- Floor value approach
      ELSE mart_ping_instance.umau_value
    END                                                                                                                  AS umau,

    -- Previous month UMAU u
    LAG(umau) OVER (PARTITION BY mart_ping_instance.dim_instance_id ORDER BY mart_ping_instance.ping_created_date_month) AS prev_umau,

    -- UMAU ratio 
    umau::FLOAT / corrected_user_count                                                                                   AS umau_ratio,

    -- Flag for tracking floor value application
    CASE WHEN mart_ping_instance.umau_value = 0 AND corrected_user_count > {{ corrected_user_count_threshold }} THEN TRUE ELSE FALSE END                  AS had_zero_umau_floored

  FROM mart_ping_instance
  WHERE mart_ping_instance.is_internal = FALSE
    AND mart_ping_instance.is_last_ping_of_month = TRUE
    AND mart_ping_instance.umau_value IS NOT NULL
    AND corrected_user_count > {{ corrected_user_count_threshold }}  -- Only user count threshold needed now
),

-- UMAU growth analysis u
umau_mom_growth_analysis AS (
  SELECT
    ping_instance_users_with_history.ping_created_date_month,
    ping_instance_users_with_history.dim_ping_instance_id,
    ping_instance_users_with_history.dim_instance_id,
    ping_instance_users_with_history.host_name,
    ping_instance_users_with_history.dim_installation_id,
    ping_instance_users_with_history.ping_deployment_type,
    ping_instance_users_with_history.corrected_user_count,
    ping_instance_users_with_history.original_umau_value,
    ping_instance_users_with_history.umau,
    ping_instance_users_with_history.prev_umau,
    ping_instance_users_with_history.umau_ratio,
    ping_instance_users_with_history.had_zero_umau_floored,

    -- UMAU growth calculation 
    CASE
      WHEN ping_instance_users_with_history.prev_umau > 0 AND ping_instance_users_with_history.prev_umau IS NOT NULL
        THEN ((ping_instance_users_with_history.umau - ping_instance_users_with_history.prev_umau) / ping_instance_users_with_history.prev_umau::FLOAT) * 100
      WHEN ping_instance_users_with_history.prev_umau = 0 AND ping_instance_users_with_history.umau > 0
        THEN 1000.0
      ELSE 0
    END AS umau_growth_pct,

    -- Log transformation 
    LN(
      CASE
        WHEN ping_instance_users_with_history.prev_umau > 0 AND ping_instance_users_with_history.prev_umau IS NOT NULL
          THEN GREATEST(umau_growth_pct + 1000, 0.001)  -- Reference the field directly
        WHEN ping_instance_users_with_history.prev_umau = 0 AND ping_instance_users_with_history.umau > 0
          THEN 2000.0
        ELSE 1000.001
      END
    )   AS log_umau_growth
  FROM ping_instance_users_with_history
  WHERE ping_instance_users_with_history.prev_umau IS NOT NULL
),

-- Growth statistics 
umau_growth_statistics AS (
  SELECT
    umau_mom_growth_analysis.ping_created_date_month,
    AVG(umau_mom_growth_analysis.umau_growth_pct)                                          AS avg_umau_growth_pct,
    STDDEV(umau_mom_growth_analysis.umau_growth_pct)                                       AS stddev_umau_growth_pct,
    AVG(umau_mom_growth_analysis.log_umau_growth)                                          AS avg_log_umau_growth,
    STDDEV(umau_mom_growth_analysis.log_umau_growth)                                       AS stddev_log_umau_growth,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY umau_mom_growth_analysis.umau_growth_pct) AS median_umau_growth_pct,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY umau_mom_growth_analysis.umau_growth_pct) AS p95_umau_growth_pct,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY umau_mom_growth_analysis.umau_growth_pct) AS p99_umau_growth_pct,
    COUNT(*)                                                                               AS sample_size
  FROM umau_mom_growth_analysis
  GROUP BY umau_mom_growth_analysis.ping_created_date_month
  HAVING COUNT(*) >= 50
),

-- Enhanced ping instance data 
ping_instance_users AS (
  SELECT
    umau_mom_growth_analysis.ping_created_date_month,
    umau_mom_growth_analysis.dim_ping_instance_id,
    umau_mom_growth_analysis.dim_instance_id,
    umau_mom_growth_analysis.host_name,
    umau_mom_growth_analysis.dim_installation_id,
    umau_mom_growth_analysis.ping_deployment_type,
    umau_mom_growth_analysis.corrected_user_count,
    umau_mom_growth_analysis.original_umau_value,
    umau_mom_growth_analysis.umau,
    umau_mom_growth_analysis.prev_umau,
    umau_mom_growth_analysis.umau_growth_pct,
    umau_mom_growth_analysis.log_umau_growth,
    umau_mom_growth_analysis.umau_ratio,
    umau_mom_growth_analysis.had_zero_umau_floored,
    umau_growth_statistics.avg_umau_growth_pct,
    umau_growth_statistics.stddev_umau_growth_pct,
    umau_growth_statistics.avg_log_umau_growth,
    umau_growth_statistics.stddev_log_umau_growth,

    -- Z-score calculations 
    CASE
      WHEN umau_growth_statistics.stddev_umau_growth_pct > 0
        THEN (umau_mom_growth_analysis.umau_growth_pct - umau_growth_statistics.avg_umau_growth_pct) / umau_growth_statistics.stddev_umau_growth_pct
      ELSE 0
    END AS umau_growth_zscore_raw,

    CASE
      WHEN umau_growth_statistics.stddev_log_umau_growth > 0
        THEN (umau_mom_growth_analysis.log_umau_growth - umau_growth_statistics.avg_log_umau_growth) / umau_growth_statistics.stddev_log_umau_growth
      ELSE 0
    END AS umau_growth_zscore_log

  FROM umau_mom_growth_analysis
  LEFT JOIN umau_growth_statistics
    ON umau_mom_growth_analysis.ping_created_date_month = umau_growth_statistics.ping_created_date_month
),

-- Ratio statistics 
ping_statistics AS (
  SELECT
    ping_instance_users.ping_created_date_month,
    AVG(ping_instance_users.umau_ratio)                   AS avg_ratio,
    STDDEV(ping_instance_users.umau_ratio)                AS stddev_ratio,
    AVG(LN(ping_instance_users.umau_ratio + 0.000001))    AS avg_log_ratio,  -- Floor approach makes this safer
    STDDEV(LN(ping_instance_users.umau_ratio + 0.000001)) AS stddev_log_ratio
  FROM ping_instance_users
  GROUP BY ping_instance_users.ping_created_date_month
),

-- Combined z-scores
z_scores AS (
  SELECT
    ping_instance_users.ping_created_date_month,
    ping_instance_users.dim_ping_instance_id,
    ping_instance_users.dim_instance_id,
    ping_instance_users.host_name,
    ping_instance_users.dim_installation_id,
    ping_instance_users.ping_deployment_type,
    ping_instance_users.corrected_user_count,
    ping_instance_users.original_umau_value,
    ping_instance_users.umau,
    ping_instance_users.prev_umau,
    ping_instance_users.umau_growth_pct,
    ping_instance_users.umau_ratio,
    ping_instance_users.had_zero_umau_floored,
    ping_instance_users.umau_growth_zscore_raw,
    ping_instance_users.umau_growth_zscore_log,
    ping_instance_users.avg_umau_growth_pct,
    ping_instance_users.stddev_umau_growth_pct,
    LN(ping_instance_users.umau_ratio + 0.000001)                                               AS log_umau_ratio,
    ping_statistics.avg_ratio,
    ping_statistics.stddev_ratio,
    ping_statistics.avg_log_ratio,
    ping_statistics.stddev_log_ratio,

    -- Ratio Z-scores 
    (ping_instance_users.umau_ratio - ping_statistics.avg_ratio) / ping_statistics.stddev_ratio AS z_score_raw,
    (log_umau_ratio - ping_statistics.avg_log_ratio) / ping_statistics.stddev_log_ratio         AS z_score_log

  FROM ping_instance_users
  LEFT JOIN ping_statistics
    ON ping_instance_users.ping_created_date_month = ping_statistics.ping_created_date_month
),

-- Duplicate detection Option 1: Same user count across installs 
same_user_count_duplicates AS (
  SELECT
    mart_ping_instance.dim_instance_id,
    mart_ping_instance.ping_created_date_month
  FROM mart_ping_instance
  WHERE mart_ping_instance.is_internal = FALSE
    AND mart_ping_instance.is_last_ping_of_month = TRUE
  GROUP BY mart_ping_instance.dim_instance_id, mart_ping_instance.ping_created_date_month, mart_ping_instance.instance_user_count
  HAVING COUNT(mart_ping_instance.dim_installation_id) > 1
),

-- Duplicate detection Option 2: Multiple installs in general
multi_install_duplicates AS (
  SELECT
    mart_ping_instance.dim_instance_id,
    mart_ping_instance.ping_created_date_month
  FROM mart_ping_instance
  WHERE mart_ping_instance.is_internal = FALSE
    AND mart_ping_instance.is_last_ping_of_month = TRUE
  GROUP BY mart_ping_instance.dim_instance_id, mart_ping_instance.ping_created_date_month
  HAVING COUNT(mart_ping_instance.dim_installation_id) > 1
),

final AS (
  SELECT
    z_scores.ping_created_date_month,
    z_scores.dim_instance_id,
    z_scores.dim_ping_instance_id,
    z_scores.dim_installation_id,
    z_scores.host_name,
    z_scores.corrected_user_count,
    z_scores.original_umau_value,
    z_scores.umau,
    z_scores.prev_umau,
    z_scores.umau_growth_pct,
    z_scores.umau_ratio,
    z_scores.log_umau_ratio,
    z_scores.z_score_raw,
    z_scores.z_score_log,
    z_scores.umau_growth_zscore_raw,
    z_scores.umau_growth_zscore_log,
    z_scores.had_zero_umau_floored,

    -- Anomaly flags 
    IFF(z_scores.z_score_log < -5, TRUE, FALSE)                                                         AS is_improbable_zscore_umau_ratio_log,
    IFF(ABS(z_scores.umau_growth_zscore_log) > 3, TRUE, FALSE)                                          AS is_anomalous_umau_growth_zscore,
    IFF(z_scores.umau_growth_zscore_log > 3, TRUE, FALSE)                                               AS is_extreme_umau_growth_spike,
    IFF(z_scores.umau_growth_zscore_log < -3, TRUE, FALSE)                                              AS is_extreme_umau_growth_crash,

    -- Zero engagement flags 
    IFF(z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 100000, TRUE, FALSE) AS is_mega_zero_engagement,
    IFF(z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 50000, TRUE, FALSE)  AS is_enterprise_zero_engagement,
    IFF(z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 10000, TRUE, FALSE)  AS is_large_zero_engagement,
    IFF(z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 1000, TRUE, FALSE)   AS is_small_zero_engagement,

    -- Low engagement flags
    IFF(z_scores.umau_ratio <= 0.00001, TRUE, FALSE)                                                    AS is_minimal_ratio_anomaly,
    IFF(z_scores.z_score_log < -3, TRUE, FALSE)                                                         AS is_low_ratio_zscore,
    IFF(z_scores.z_score_log < -2, TRUE, FALSE)                                                         AS is_moderate_ratio_zscore,

    -- Size-based minimal engagement 
    IFF(z_scores.corrected_user_count >= 100000 AND z_scores.umau_ratio < 0.001, TRUE, FALSE)           AS is_mega_minimal_engagement,
    IFF(z_scores.corrected_user_count >= 50000 AND z_scores.umau_ratio < 0.005, TRUE, FALSE)            AS is_enterprise_minimal_engagement,
    IFF(z_scores.corrected_user_count >= 10000 AND z_scores.umau_ratio < 0.01, TRUE, FALSE)             AS is_large_minimal_engagement,

    -- Advanced pattern detection 
    IFF(
      z_scores.corrected_user_count >= 20000
      AND z_scores.umau <= 10, -- Massive user base but single-digit UMAU
      TRUE, FALSE
    )                                                                                                   AS is_impossible_scale_mismatch,

    -- Combined confidence levels 
    IFF(
      (z_scores.z_score_log < -5)
      OR (ABS(z_scores.umau_growth_zscore_log) > 3)
      OR (z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 50000)
      OR (z_scores.umau_ratio <= 0.00001 AND z_scores.corrected_user_count >= 20000),
      TRUE, FALSE
    )                                                                                                   AS is_high_confidence_anomaly,

    IFF(
      (z_scores.z_score_log < -3)
      OR (z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 10000)
      OR (z_scores.umau_ratio < 0.005 AND z_scores.corrected_user_count >= 5000)
      OR (ABS(z_scores.umau_growth_zscore_log) > 2),
      TRUE, FALSE
    )                                                                                                   AS is_medium_confidence_anomaly,

    IFF(
      (z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 1000)
      OR (z_scores.umau_ratio < 0.02 AND z_scores.corrected_user_count >= 5000),
      TRUE, FALSE
    )                                                                                                   AS is_low_confidence_anomaly,

    -- Classification 
    CASE
      WHEN z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 100000 THEN 'Massive Zero Engagement'
      WHEN z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 50000 THEN 'Enterprise Zero Engagement'
      WHEN ABS(z_scores.umau_growth_zscore_log) > 10 THEN 'Extreme Growth Anomaly'
      WHEN z_scores.umau_ratio <= 0.00001 AND z_scores.corrected_user_count >= 20000 THEN 'Impossible UMAU Ratio'
      WHEN ABS(z_scores.umau_growth_zscore_log) > 3 THEN 'UMAU Growth Anomaly'
      WHEN z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 10000 THEN 'Large Zero Engagement'
      WHEN z_scores.z_score_log < -3 THEN 'Low Ratio Anomaly'
      WHEN z_scores.had_zero_umau_floored = TRUE AND z_scores.corrected_user_count >= 1000 THEN 'Small Zero Engagement'
      ELSE 'NORMAL: Standard Pattern'
    END                                                                                                 AS anomaly_pattern_classification,

    -- Duplicate flags using full reference names
    IFF(same_user_count_duplicates.dim_instance_id IS NOT NULL, TRUE, FALSE)                            AS is_likely_duplicate_same_large_user_count,
    IFF(multi_install_duplicates.dim_instance_id IS NOT NULL, TRUE, FALSE)                              AS is_likely_duplicate_multiple_installs,

    -- Context fields
    z_scores.avg_umau_growth_pct                                                                        AS monthly_population_avg_umau_growth,
    z_scores.stddev_umau_growth_pct                                                                     AS monthly_population_stddev_umau_growth

  FROM z_scores
  LEFT JOIN same_user_count_duplicates
    ON z_scores.dim_instance_id = same_user_count_duplicates.dim_instance_id
      AND z_scores.ping_created_date_month = same_user_count_duplicates.ping_created_date_month
  LEFT JOIN multi_install_duplicates
    ON z_scores.dim_instance_id = multi_install_duplicates.dim_instance_id
      AND z_scores.ping_created_date_month = multi_install_duplicates.ping_created_date_month
)

SELECT *
FROM final
