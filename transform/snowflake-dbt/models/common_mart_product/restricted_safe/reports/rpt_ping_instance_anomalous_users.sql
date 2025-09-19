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
    mart_ping_instance.major_minor_version,

    -- Corrected user count
    CASE WHEN mart_ping_instance.instance_user_count < mart_ping_instance.umau_value 
         THEN mart_ping_instance.umau_value
         ELSE mart_ping_instance.instance_user_count
    END AS corrected_user_count,

    -- Store original UMAU for reference  
    mart_ping_instance.umau_value AS original_umau_value,

    -- Use reference UMAU calculation (no floor value)
    CASE
      WHEN mart_ping_instance.umau_value < 0 THEN 0
      ELSE mart_ping_instance.umau_value
    END AS umau,

    -- Previous month UMAU for growth analysis
    LAG(umau) OVER (PARTITION BY mart_ping_instance.dim_instance_id ORDER BY mart_ping_instance.ping_created_date_month) AS prev_umau,

    -- UMAU ratio calculation
    umau::FLOAT / corrected_user_count AS umau_ratio,

    -- Flag for tracking zero UMAU (not floored)
    CASE WHEN mart_ping_instance.umau_value = 0 THEN TRUE ELSE FALSE END AS had_zero_umau

  FROM mart_ping_instance
  WHERE mart_ping_instance.is_internal = FALSE
    AND mart_ping_instance.is_last_ping_of_month = TRUE
    AND mart_ping_instance.ping_deployment_type = 'Self-Managed'
    AND mart_ping_instance.ping_product_tier = 'Free'
    AND mart_ping_instance.umau_value IS NOT NULL
    AND corrected_user_count > 0
    -- Reference population filter: include umau > 0 OR large instances with zero UMAU
    AND (mart_ping_instance.umau_value > 0 
         OR corrected_user_count > {{ corrected_user_count_threshold }})
),

-- UMAU growth analysis
umau_mom_growth_analysis AS (
  SELECT
    ping_instance_users_with_history.ping_created_date_month,
    ping_instance_users_with_history.dim_ping_instance_id,
    ping_instance_users_with_history.dim_instance_id,
    ping_instance_users_with_history.host_name,
    ping_instance_users_with_history.dim_installation_id,
    ping_instance_users_with_history.ping_deployment_type,
    ping_instance_users_with_history.major_minor_version,
    ping_instance_users_with_history.corrected_user_count,
    ping_instance_users_with_history.original_umau_value,
    ping_instance_users_with_history.umau,
    ping_instance_users_with_history.prev_umau,
    ping_instance_users_with_history.umau_ratio,
    ping_instance_users_with_history.had_zero_umau,

    -- UMAU growth calculation 
    CASE
      WHEN ping_instance_users_with_history.prev_umau > 0 AND ping_instance_users_with_history.prev_umau IS NOT NULL
        THEN ((ping_instance_users_with_history.umau - ping_instance_users_with_history.prev_umau) / ping_instance_users_with_history.prev_umau::FLOAT) * 100
      WHEN ping_instance_users_with_history.prev_umau = 0 AND ping_instance_users_with_history.umau > 0
        THEN 1000.0
      ELSE 0
    END AS umau_growth_pct,

    -- Log transformation for growth analysis
    LN(
      CASE
        WHEN ping_instance_users_with_history.prev_umau > 0 AND ping_instance_users_with_history.prev_umau IS NOT NULL
          THEN GREATEST(
            ((ping_instance_users_with_history.umau - ping_instance_users_with_history.prev_umau) / ping_instance_users_with_history.prev_umau::FLOAT) * 100 + 1000, 
            0.001
          )
        WHEN ping_instance_users_with_history.prev_umau = 0 AND ping_instance_users_with_history.umau > 0
          THEN 2000.0
        ELSE 1000.001
      END
    ) AS log_umau_growth

  FROM ping_instance_users_with_history
  WHERE ping_instance_users_with_history.prev_umau IS NOT NULL
),

-- Growth statistics 
umau_growth_statistics AS (
  SELECT
    umau_mom_growth_analysis.ping_created_date_month,
    AVG(umau_mom_growth_analysis.umau_growth_pct) AS avg_umau_growth_pct,
    STDDEV(umau_mom_growth_analysis.umau_growth_pct) AS stddev_umau_growth_pct,
    AVG(umau_mom_growth_analysis.log_umau_growth) AS avg_log_umau_growth,
    STDDEV(umau_mom_growth_analysis.log_umau_growth) AS stddev_log_umau_growth,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY umau_mom_growth_analysis.umau_growth_pct) AS median_umau_growth_pct,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY umau_mom_growth_analysis.umau_growth_pct) AS p95_umau_growth_pct,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY umau_mom_growth_analysis.umau_growth_pct) AS p99_umau_growth_pct,
    COUNT(*) AS sample_size
  FROM umau_mom_growth_analysis
  GROUP BY umau_mom_growth_analysis.ping_created_date_month
  HAVING COUNT(*) >= 50
),

-- Reference Z-score calculation: match original methodology
reference_z_scores AS (
  SELECT
    ping_instance_users_with_history.ping_created_date_month,
    ping_instance_users_with_history.dim_ping_instance_id,
    ping_instance_users_with_history.dim_instance_id,
    ping_instance_users_with_history.host_name,
    ping_instance_users_with_history.dim_installation_id,
    ping_instance_users_with_history.ping_deployment_type,
    ping_instance_users_with_history.major_minor_version,
    ping_instance_users_with_history.corrected_user_count,
    ping_instance_users_with_history.original_umau_value,
    ping_instance_users_with_history.umau,
    ping_instance_users_with_history.umau_ratio,
    ping_instance_users_with_history.had_zero_umau,

    -- Reference log transformation
    LN(ping_instance_users_with_history.umau_ratio + 0.000001) AS log_umau_ratio,

    -- Reference population statistics: same filter as base population
    AVG(ping_instance_users_with_history.umau_ratio) 
      OVER (PARTITION BY ping_instance_users_with_history.ping_created_date_month) AS avg_ratio,
    STDDEV(ping_instance_users_with_history.umau_ratio) 
      OVER (PARTITION BY ping_instance_users_with_history.ping_created_date_month) AS stddev_ratio,
    AVG(LN(ping_instance_users_with_history.umau_ratio + 0.000001)) 
      OVER (PARTITION BY ping_instance_users_with_history.ping_created_date_month) AS avg_log_ratio,
    STDDEV(LN(ping_instance_users_with_history.umau_ratio + 0.000001)) 
      OVER (PARTITION BY ping_instance_users_with_history.ping_created_date_month) AS stddev_log_ratio

  FROM ping_instance_users_with_history
),

-- Enhanced ping instance data with growth analysis
ping_instance_users AS (
  SELECT
    reference_z_scores.ping_created_date_month,
    reference_z_scores.dim_ping_instance_id,
    reference_z_scores.dim_instance_id,
    reference_z_scores.host_name,
    reference_z_scores.dim_installation_id,
    reference_z_scores.ping_deployment_type,
    reference_z_scores.major_minor_version,
    reference_z_scores.corrected_user_count,
    reference_z_scores.original_umau_value,
    reference_z_scores.umau,
    reference_z_scores.umau_ratio,
    reference_z_scores.log_umau_ratio,
    reference_z_scores.had_zero_umau,
    reference_z_scores.avg_ratio,
    reference_z_scores.stddev_ratio,
    reference_z_scores.avg_log_ratio,
    reference_z_scores.stddev_log_ratio,
    
    -- Add growth analysis data
    umau_mom_growth_analysis.umau_growth_pct,
    umau_mom_growth_analysis.log_umau_growth,
    umau_mom_growth_analysis.prev_umau,
    umau_growth_statistics.avg_umau_growth_pct,
    umau_growth_statistics.stddev_umau_growth_pct,
    umau_growth_statistics.avg_log_umau_growth,
    umau_growth_statistics.stddev_log_umau_growth,

    -- Z-score calculations (reference method)
    (reference_z_scores.umau_ratio - reference_z_scores.avg_ratio) / reference_z_scores.stddev_ratio AS z_score_raw,
    (reference_z_scores.log_umau_ratio - reference_z_scores.avg_log_ratio) / reference_z_scores.stddev_log_ratio AS z_score_log,

    -- UMAU growth Z-scores 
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

  FROM reference_z_scores
  LEFT JOIN umau_mom_growth_analysis
    ON reference_z_scores.dim_instance_id = umau_mom_growth_analysis.dim_instance_id 
    AND reference_z_scores.ping_created_date_month = umau_mom_growth_analysis.ping_created_date_month
  LEFT JOIN umau_growth_statistics
    ON reference_z_scores.ping_created_date_month = umau_growth_statistics.ping_created_date_month
),

-- Duplicate detection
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
    ping_instance_users.ping_created_date_month,
    ping_instance_users.dim_instance_id,
    ping_instance_users.dim_ping_instance_id,
    ping_instance_users.dim_installation_id,
    ping_instance_users.host_name,
    ping_instance_users.major_minor_version,
    ping_instance_users.corrected_user_count,
    ping_instance_users.original_umau_value,
    ping_instance_users.umau,
    ping_instance_users.prev_umau,
    ping_instance_users.umau_growth_pct,
    ping_instance_users.umau_ratio,
    ping_instance_users.log_umau_ratio,
    ping_instance_users.z_score_raw,
    ping_instance_users.z_score_log,
    ping_instance_users.umau_growth_zscore_raw,
    ping_instance_users.umau_growth_zscore_log,
    ping_instance_users.had_zero_umau,

    -- Anomaly flags using reference thresholds
    IFF(ping_instance_users.z_score_log < -5, TRUE, FALSE) AS is_improbable_zscore_umau_ratio_log,
    IFF(ABS(ping_instance_users.umau_growth_zscore_log) > 3, TRUE, FALSE) AS is_anomalous_umau_growth_zscore,
    IFF(ping_instance_users.umau_growth_zscore_log > 3, TRUE, FALSE) AS is_extreme_umau_growth_spike,
    IFF(ping_instance_users.umau_growth_zscore_log < -3, TRUE, FALSE) AS is_extreme_umau_growth_crash,

    -- Zero engagement flags
    IFF(ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 100000, TRUE, FALSE) AS is_mega_zero_engagement,
    IFF(ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 50000, TRUE, FALSE) AS is_enterprise_zero_engagement,
    IFF(ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 10000, TRUE, FALSE) AS is_large_zero_engagement,
    IFF(ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 1000, TRUE, FALSE) AS is_small_zero_engagement,

    -- Low engagement flags
    IFF(ping_instance_users.umau_ratio <= 0.00001, TRUE, FALSE) AS is_minimal_ratio_anomaly,
    IFF(ping_instance_users.z_score_log < -5, TRUE, FALSE) AS is_low_ratio_zscore,
    IFF(ping_instance_users.z_score_log < -3, TRUE, FALSE) AS is_moderate_ratio_zscore,

    -- Size-based minimal engagement 
    IFF(ping_instance_users.corrected_user_count >= 100000 AND ping_instance_users.umau_ratio < 0.001, TRUE, FALSE) AS is_mega_minimal_engagement,
    IFF(ping_instance_users.corrected_user_count >= 50000 AND ping_instance_users.umau_ratio < 0.005, TRUE, FALSE) AS is_enterprise_minimal_engagement,
    IFF(ping_instance_users.corrected_user_count >= 10000 AND ping_instance_users.umau_ratio < 0.01, TRUE, FALSE) AS is_large_minimal_engagement,

    -- Advanced pattern detection 
    IFF(
      ping_instance_users.corrected_user_count >= 20000
      AND ping_instance_users.umau = 0,
      TRUE, FALSE
    ) AS is_impossible_scale_mismatch,

    -- Combined confidence levels
    IFF(
      (ping_instance_users.z_score_log < -5)
      OR (ABS(ping_instance_users.umau_growth_zscore_log) > 3)
      OR (ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 50000)
      OR (ping_instance_users.umau_ratio <= 0.00001 AND ping_instance_users.corrected_user_count >= 20000),
      TRUE, FALSE
    ) AS is_high_confidence_anomaly,

    IFF(
      (ping_instance_users.z_score_log < -3)
      OR (ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 10000)
      OR (ping_instance_users.umau_ratio < 0.005 AND ping_instance_users.corrected_user_count >= 5000)
      OR (ABS(ping_instance_users.umau_growth_zscore_log) > 2),
      TRUE, FALSE
    ) AS is_medium_confidence_anomaly,

    IFF(
      (ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 1000)
      OR (ping_instance_users.umau_ratio < 0.02 AND ping_instance_users.corrected_user_count >= 5000),
      TRUE, FALSE
    ) AS is_low_confidence_anomaly,

    -- Classification
    CASE
      WHEN ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 100000 THEN 'Massive Zero Engagement'
      WHEN ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 50000 THEN 'Enterprise Zero Engagement'
      WHEN ABS(ping_instance_users.umau_growth_zscore_log) > 8 THEN 'Extreme Growth Anomaly'
      WHEN ping_instance_users.umau_ratio <= 0.00001 AND ping_instance_users.corrected_user_count >= 20000 THEN 'Impossible UMAU Ratio'
      WHEN ABS(ping_instance_users.umau_growth_zscore_log) > 3 THEN 'UMAU Growth Anomaly'
      WHEN ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 10000 THEN 'Large Zero Engagement'
      WHEN ping_instance_users.z_score_log < -5 THEN 'Low Ratio Anomaly'
      WHEN ping_instance_users.had_zero_umau = TRUE AND ping_instance_users.corrected_user_count >= 1000 THEN 'Small Zero Engagement'
      ELSE 'NORMAL: Standard Pattern'
    END AS anomaly_pattern_classification,

    -- Duplicate flags
    IFF(same_user_count_duplicates.dim_instance_id IS NOT NULL, TRUE, FALSE) AS is_likely_duplicate_same_large_user_count,
    IFF(multi_install_duplicates.dim_instance_id IS NOT NULL, TRUE, FALSE) AS is_likely_duplicate_multiple_installs,

    -- Context fields
    ping_instance_users.avg_umau_growth_pct AS monthly_population_avg_umau_growth,
    ping_instance_users.stddev_umau_growth_pct AS monthly_population_stddev_umau_growth,
    ping_instance_users.avg_ratio AS monthly_population_avg_ratio,
    ping_instance_users.stddev_ratio AS monthly_population_stddev_ratio,
    ping_instance_users.avg_log_ratio AS monthly_population_avg_log_ratio,
    ping_instance_users.stddev_log_ratio AS monthly_population_stddev_log_ratio

  FROM ping_instance_users
  LEFT JOIN same_user_count_duplicates
    ON ping_instance_users.dim_instance_id = same_user_count_duplicates.dim_instance_id
      AND ping_instance_users.ping_created_date_month = same_user_count_duplicates.ping_created_date_month
  LEFT JOIN multi_install_duplicates
    ON ping_instance_users.dim_instance_id = multi_install_duplicates.dim_instance_id
      AND ping_instance_users.ping_created_date_month = multi_install_duplicates.ping_created_date_month
)

SELECT *
FROM final