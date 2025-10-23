{{ config(
    tags=["product"]
) }}

{% set corrected_user_count_threshold = 100 %}

{{ simple_cte([
    ('prep_ping_instance', 'prep_ping_instance'),
    ('prep_ping_instance_date_flags', 'prep_ping_instance_date_flags')
]) }},

ping_instance_users_with_history AS (
  SELECT
    DATE_TRUNC('MONTH', prep_ping_instance.ping_created_at)::DATE                                                             AS ping_created_date_month,
    prep_ping_instance.dim_ping_instance_id,
    prep_ping_instance.dim_instance_id,
    prep_ping_instance.dim_installation_id,

    -- Corrected user count
    CASE WHEN prep_ping_instance.instance_user_count < prep_ping_instance.umau_value
        THEN prep_ping_instance.umau_value
      ELSE prep_ping_instance.instance_user_count
    END                                                                                                                       AS corrected_user_count,

    prep_ping_instance.umau_value                                                                                             AS original_umau_value, -- Store original UMAU for reference  
    IFF(prep_ping_instance.umau_value < 0, 0, prep_ping_instance.umau_value)                                                  AS umau, -- avoid negative values

    -- Previous month instance_user_count for growth analysis
    LAG(
      CASE WHEN prep_ping_instance.instance_user_count < prep_ping_instance.umau_value
        THEN prep_ping_instance.umau_value
        ELSE prep_ping_instance.instance_user_count
        END) 
      OVER (
        PARTITION BY prep_ping_instance.dim_installation_id 
        ORDER BY DATE_TRUNC('MONTH', prep_ping_instance.ping_created_at)::DATE)                                               AS prev_user_count,

    -- Previous month UMAU for growth analysis
    LAG(umau) OVER (PARTITION BY prep_ping_instance.dim_installation_id 
      ORDER BY DATE_TRUNC('MONTH', prep_ping_instance.ping_created_at)::DATE)                                                 AS prev_umau,

    -- UMAU ratio calculation
    umau::FLOAT / corrected_user_count                                                                                        AS umau_ratio,

    -- Flag for tracking zero UMAU (not floored)
    IFF(prep_ping_instance.umau_value = 0, TRUE, FALSE)                                                                       AS had_zero_umau

  FROM prep_ping_instance
  INNER JOIN prep_ping_instance_date_flags
    ON prep_ping_instance.dim_ping_instance_id = prep_ping_instance_date_flags.dim_ping_instance_id
  WHERE prep_ping_instance.is_internal = FALSE
    AND prep_ping_instance.ping_deployment_type = 'Self-Managed'
    AND prep_ping_instance.product_tier = 'Free'
    AND prep_ping_instance.umau_value IS NOT NULL
    AND corrected_user_count > 0
    -- Reference population filter: include umau > 0 OR large instances with zero UMAU
    AND (
      prep_ping_instance.umau_value > 0
      OR corrected_user_count > {{ corrected_user_count_threshold }}
    )
    -- Use the pre-computed flag from prep_ping_instance_date_flags
    AND prep_ping_instance_date_flags.last_ping_of_month_flag = TRUE
),

-- USER COUNT growth analysis (parallel to UMAU growth) 
user_count_mom_growth_analysis AS (
  SELECT
    ping_instance_users_with_history.ping_created_date_month,
    ping_instance_users_with_history.dim_ping_instance_id,
    ping_instance_users_with_history.dim_instance_id,
    ping_instance_users_with_history.dim_installation_id,
    ping_instance_users_with_history.corrected_user_count,
    ping_instance_users_with_history.original_umau_value,
    ping_instance_users_with_history.umau,
    ping_instance_users_with_history.prev_user_count,
    ping_instance_users_with_history.prev_umau,
    ping_instance_users_with_history.umau_ratio,
    ping_instance_users_with_history.had_zero_umau,

    -- USER COUNT growth calculation
    CASE
      WHEN ping_instance_users_with_history.prev_user_count > 0 AND ping_instance_users_with_history.prev_user_count IS NOT NULL
        THEN ((ping_instance_users_with_history.corrected_user_count - ping_instance_users_with_history.prev_user_count) / ping_instance_users_with_history.prev_user_count::FLOAT) * 100
      WHEN ping_instance_users_with_history.prev_user_count = 0 AND ping_instance_users_with_history.corrected_user_count > 0
        THEN 1000.0
      ELSE 0
    END AS user_count_growth_pct,

    -- Log transformation for USER COUNT growth analysis
    LN(
      CASE
        WHEN ping_instance_users_with_history.prev_user_count > 0 AND ping_instance_users_with_history.prev_user_count IS NOT NULL
          THEN GREATEST(
              ((ping_instance_users_with_history.corrected_user_count - ping_instance_users_with_history.prev_user_count) / ping_instance_users_with_history.prev_user_count::FLOAT) * 100 + 1000,
              0.001
            )
        WHEN ping_instance_users_with_history.prev_user_count = 0 AND ping_instance_users_with_history.corrected_user_count > 0
          THEN 2000.0
        ELSE 1000.001
      END
    )   AS log_user_count_growth,

    -- UMAU growth calculation 
    CASE
      WHEN ping_instance_users_with_history.prev_umau > 0 AND ping_instance_users_with_history.prev_umau IS NOT NULL
        THEN ((ping_instance_users_with_history.umau - ping_instance_users_with_history.prev_umau) / ping_instance_users_with_history.prev_umau::FLOAT) * 100
      WHEN ping_instance_users_with_history.prev_umau = 0 AND ping_instance_users_with_history.umau > 0
        THEN 1000.0
      ELSE 0
    END AS umau_growth_pct,

    -- Log transformation for UMAU growth analysis 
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
    )   AS log_umau_growth

  FROM ping_instance_users_with_history
  WHERE ping_instance_users_with_history.prev_user_count IS NOT NULL
    AND ping_instance_users_with_history.prev_umau IS NOT NULL
),

-- Growth statistics for USER COUNT
user_count_growth_statistics AS (
  SELECT
    user_count_mom_growth_analysis.ping_created_date_month,
    AVG(user_count_mom_growth_analysis.user_count_growth_pct)                                          AS avg_user_count_growth_pct,
    STDDEV(user_count_mom_growth_analysis.user_count_growth_pct)                                       AS stddev_user_count_growth_pct,
    AVG(user_count_mom_growth_analysis.log_user_count_growth)                                          AS avg_log_user_count_growth,
    STDDEV(user_count_mom_growth_analysis.log_user_count_growth)                                       AS stddev_log_user_count_growth,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY user_count_mom_growth_analysis.user_count_growth_pct) AS median_user_count_growth_pct,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY user_count_mom_growth_analysis.user_count_growth_pct) AS p95_user_count_growth_pct,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY user_count_mom_growth_analysis.user_count_growth_pct) AS p99_user_count_growth_pct,
    COUNT(*)                                                                                           AS sample_size
  FROM user_count_mom_growth_analysis
  GROUP BY user_count_mom_growth_analysis.ping_created_date_month
  HAVING COUNT(*) >= 50
),

-- Growth statistics for UMAU
umau_growth_statistics AS (
  SELECT
    user_count_mom_growth_analysis.ping_created_date_month,
    AVG(user_count_mom_growth_analysis.umau_growth_pct)                                          AS avg_umau_growth_pct,
    STDDEV(user_count_mom_growth_analysis.umau_growth_pct)                                       AS stddev_umau_growth_pct,
    AVG(user_count_mom_growth_analysis.log_umau_growth)                                          AS avg_log_umau_growth,
    STDDEV(user_count_mom_growth_analysis.log_umau_growth)                                       AS stddev_log_umau_growth,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY user_count_mom_growth_analysis.umau_growth_pct) AS median_umau_growth_pct,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY user_count_mom_growth_analysis.umau_growth_pct) AS p95_umau_growth_pct,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY user_count_mom_growth_analysis.umau_growth_pct) AS p99_umau_growth_pct,
    COUNT(*)                                                                                     AS sample_size
  FROM user_count_mom_growth_analysis
  GROUP BY user_count_mom_growth_analysis.ping_created_date_month
  HAVING COUNT(*) >= 50
),

-- Reference Z-score calculation: match original methodology
reference_z_scores AS (
  SELECT
    ping_instance_users_with_history.ping_created_date_month,
    ping_instance_users_with_history.dim_ping_instance_id,
    ping_instance_users_with_history.dim_instance_id,
    ping_instance_users_with_history.dim_installation_id,
    ping_instance_users_with_history.corrected_user_count,
    ping_instance_users_with_history.original_umau_value,
    ping_instance_users_with_history.umau,
    ping_instance_users_with_history.umau_ratio,
    ping_instance_users_with_history.had_zero_umau,

    -- Reference log transformation
    LN(ping_instance_users_with_history.umau_ratio + 0.000001)                     AS log_umau_ratio,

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

--  ping instance data with user count and UMAU growth analysis
ping_instance_users AS (
  SELECT
    reference_z_scores.ping_created_date_month,
    reference_z_scores.dim_ping_instance_id,
    reference_z_scores.dim_instance_id,
    reference_z_scores.dim_installation_id,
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

    -- USER COUNT growth analysis data 
    user_count_mom_growth_analysis.user_count_growth_pct,
    user_count_mom_growth_analysis.log_user_count_growth,
    user_count_mom_growth_analysis.prev_user_count,
    user_count_growth_statistics.avg_user_count_growth_pct,
    user_count_growth_statistics.stddev_user_count_growth_pct,
    user_count_growth_statistics.avg_log_user_count_growth,
    user_count_growth_statistics.stddev_log_user_count_growth,

    -- UMAU growth analysis data 
    user_count_mom_growth_analysis.umau_growth_pct,
    user_count_mom_growth_analysis.log_umau_growth,
    user_count_mom_growth_analysis.prev_umau,
    umau_growth_statistics.avg_umau_growth_pct,
    umau_growth_statistics.stddev_umau_growth_pct,
    umau_growth_statistics.avg_log_umau_growth,
    umau_growth_statistics.stddev_log_umau_growth,

    -- Z-score calculations (reference method for UMAU ratio)
    (reference_z_scores.umau_ratio - reference_z_scores.avg_ratio) / reference_z_scores.stddev_ratio             AS z_score_raw,
    (reference_z_scores.log_umau_ratio - reference_z_scores.avg_log_ratio) / reference_z_scores.stddev_log_ratio AS z_score_log,

    -- UMAU growth Z-scores 
    CASE
      WHEN umau_growth_statistics.stddev_umau_growth_pct > 0
        THEN (user_count_mom_growth_analysis.umau_growth_pct - umau_growth_statistics.avg_umau_growth_pct) / umau_growth_statistics.stddev_umau_growth_pct
      ELSE 0
    END                                                                                                          AS umau_growth_zscore_raw,

    CASE
      WHEN umau_growth_statistics.stddev_log_umau_growth > 0
        THEN (user_count_mom_growth_analysis.log_umau_growth - umau_growth_statistics.avg_log_umau_growth) / umau_growth_statistics.stddev_log_umau_growth
      ELSE 0
    END                                                                                                          AS umau_growth_zscore_log,

    -- USER COUNT growth Z-scores 
    CASE
      WHEN user_count_growth_statistics.stddev_user_count_growth_pct > 0
        THEN (user_count_mom_growth_analysis.user_count_growth_pct - user_count_growth_statistics.avg_user_count_growth_pct) / user_count_growth_statistics.stddev_user_count_growth_pct
      ELSE 0
    END                                                                                                          AS user_count_growth_zscore_raw,

    CASE
      WHEN user_count_growth_statistics.stddev_log_user_count_growth > 0
        THEN (user_count_mom_growth_analysis.log_user_count_growth - user_count_growth_statistics.avg_log_user_count_growth) / user_count_growth_statistics.stddev_log_user_count_growth
      ELSE 0
    END                                                                                                          AS user_count_growth_zscore_log

  FROM reference_z_scores
  LEFT JOIN user_count_mom_growth_analysis
    ON reference_z_scores.dim_instance_id = user_count_mom_growth_analysis.dim_instance_id
      AND reference_z_scores.dim_installation_id = user_count_mom_growth_analysis.dim_installation_id
      AND reference_z_scores.ping_created_date_month = user_count_mom_growth_analysis.ping_created_date_month
  LEFT JOIN user_count_growth_statistics
    ON reference_z_scores.ping_created_date_month = user_count_growth_statistics.ping_created_date_month
  LEFT JOIN umau_growth_statistics
    ON reference_z_scores.ping_created_date_month = umau_growth_statistics.ping_created_date_month
),

-- PERMANENT EXCLUSION - Identify instances that were EVER flagged 
instances_ever_flagged AS (
  SELECT DISTINCT
    dim_instance_id,
    MAX(COALESCE (z_score_log < -5, FALSE))                      AS ever_flagged_ratio,
    MAX(COALESCE (ABS(umau_growth_zscore_log) > 5, FALSE))       AS ever_flagged_umau_growth,
    MAX(COALESCE (ABS(user_count_growth_zscore_log) > 5, FALSE)) AS ever_flagged_user_count_growth
  FROM ping_instance_users
  GROUP BY dim_instance_id
),

-- Duplicate detection with ranking to keep first record
same_user_count_duplicates AS (
  SELECT
    prep_ping_instance.dim_instance_id,
    prep_ping_instance.dim_installation_id,
    prep_ping_instance.dim_ping_instance_id,
    DATE_TRUNC('MONTH', prep_ping_instance.ping_created_at)::DATE AS ping_created_date_month,
    prep_ping_instance.instance_user_count,
    
    -- Count how many installations have this same user_count
    COUNT(*) OVER (
      PARTITION BY 
        prep_ping_instance.dim_instance_id,
        ping_created_date_month,
        prep_ping_instance.instance_user_count
    ) AS duplicate_count,
    
    -- Rank them - keep the first (earliest ping), flag the rest
    ROW_NUMBER() OVER (
      PARTITION BY 
        prep_ping_instance.dim_instance_id,
        ping_created_date_month,
        prep_ping_instance.instance_user_count
      ORDER BY 
        prep_ping_instance.ping_created_at,  -- Earliest wins
        prep_ping_instance.dim_installation_id  -- Tie-breaker
    ) AS duplicate_rank
    
  FROM prep_ping_instance
  INNER JOIN prep_ping_instance_date_flags
    ON prep_ping_instance.dim_ping_instance_id = prep_ping_instance_date_flags.dim_ping_instance_id
  WHERE prep_ping_instance.is_internal = FALSE
    AND prep_ping_instance_date_flags.last_ping_of_month_flag = TRUE
    AND prep_ping_instance.instance_user_count >= 10  -- Your original threshold
  QUALIFY duplicate_count > 1  -- Only include records that have duplicates
),

multi_install_duplicates AS (
  SELECT
    prep_ping_instance.dim_instance_id,
    prep_ping_instance.dim_installation_id,
    prep_ping_instance.dim_ping_instance_id,
    DATE_TRUNC('MONTH', prep_ping_instance.ping_created_at)::DATE AS ping_created_date_month,
    prep_ping_instance.instance_user_count,
    
    -- Count total installations
    COUNT(*) OVER (
      PARTITION BY 
        prep_ping_instance.dim_instance_id,
        ping_created_date_month
    ) AS installation_count,
    
    -- Rank them - keep the largest user_count, flag the rest
    ROW_NUMBER() OVER (
      PARTITION BY 
        prep_ping_instance.dim_instance_id,
        ping_created_date_month
      ORDER BY 
        prep_ping_instance.instance_user_count DESC,  -- Highest user count wins
        prep_ping_instance.ping_created_at,           -- Tie-breaker: earliest
        prep_ping_instance.dim_installation_id        -- Final tie-breaker
    ) AS installation_rank
    
  FROM prep_ping_instance
  INNER JOIN prep_ping_instance_date_flags
    ON prep_ping_instance.dim_ping_instance_id = prep_ping_instance_date_flags.dim_ping_instance_id
  WHERE prep_ping_instance.is_internal = FALSE
    AND prep_ping_instance_date_flags.last_ping_of_month_flag = TRUE
  QUALIFY installation_count > 1  -- Only include instances with multiple installations
),

final AS (
  SELECT
    ping_instance_users.ping_created_date_month,
    ping_instance_users.dim_instance_id,
    ping_instance_users.dim_ping_instance_id,
    ping_instance_users.dim_installation_id,
    ping_instance_users.corrected_user_count,
    ping_instance_users.original_umau_value,
    ping_instance_users.umau,
    ping_instance_users.prev_umau,
    ping_instance_users.prev_user_count,
    ping_instance_users.umau_growth_pct,
    ping_instance_users.user_count_growth_pct,
    ping_instance_users.umau_ratio,
    ping_instance_users.log_umau_ratio,
    ping_instance_users.z_score_raw,
    ping_instance_users.z_score_log,
    ping_instance_users.umau_growth_zscore_raw,
    ping_instance_users.umau_growth_zscore_log,
    ping_instance_users.user_count_growth_zscore_raw,
    ping_instance_users.user_count_growth_zscore_log,
    ping_instance_users.had_zero_umau,

    -- Use permanent exclusion flags from instances_ever_flagged 
    instances_ever_flagged.ever_flagged_ratio                                AS is_improbable_zscore_umau_ratio_log,
    instances_ever_flagged.ever_flagged_umau_growth                          AS is_anomalous_umau_growth_zscore,
    instances_ever_flagged.ever_flagged_user_count_growth                    AS is_anomalous_user_count_growth_zscore,

    IFF(
      ping_instance_users.corrected_user_count >= 20000
      AND ping_instance_users.umau = 0,
      TRUE, 
      FALSE
    )                                                                        AS is_impossible_scale_mismatch,

    IFF(
      instances_ever_flagged.ever_flagged_ratio = TRUE
      AND instances_ever_flagged.ever_flagged_user_count_growth = TRUE,
      TRUE, 
      FALSE
    )                                                                        AS is_high_confidence_anomaly,

    IFF(
      same_user_count_duplicates.dim_instance_id IS NOT NULL 
      AND same_user_count_duplicates.duplicate_rank > 1, 
      TRUE, 
      FALSE
    )                                                                        AS is_likely_duplicate_same_large_user_count,
    
    IFF(
      multi_install_duplicates.dim_instance_id IS NOT NULL 
      AND multi_install_duplicates.installation_rank > 1,  
      TRUE, 
      FALSE
    )                                                                        AS is_likely_duplicate_multiple_installs,
    
    IFF(
      is_likely_duplicate_same_large_user_count = TRUE 
      OR is_likely_duplicate_multiple_installs = TRUE,
      TRUE, 
      FALSE
    )                                                                        AS is_likely_duplicate,

    IFF(
      is_anomalous_user_count_growth_zscore = TRUE
      OR is_likely_duplicate = TRUE,
      TRUE, 
      FALSE
    )                                                                        AS is_anomalous_or_duplicate,

    -- Context fields - UMAU
    ping_instance_users.avg_umau_growth_pct                                  AS monthly_population_avg_umau_growth,
    ping_instance_users.stddev_umau_growth_pct                               AS monthly_population_stddev_umau_growth,

    -- Context fields - USER COUNT 
    ping_instance_users.avg_user_count_growth_pct                            AS monthly_population_avg_user_count_growth,
    ping_instance_users.stddev_user_count_growth_pct                         AS monthly_population_stddev_user_count_growth,

    -- UMAU ratio context
    ping_instance_users.avg_ratio                                            AS monthly_population_avg_ratio,
    ping_instance_users.stddev_ratio                                         AS monthly_population_stddev_ratio,
    ping_instance_users.avg_log_ratio                                        AS monthly_population_avg_log_ratio,
    ping_instance_users.stddev_log_ratio                                     AS monthly_population_stddev_log_ratio

  FROM ping_instance_users
  INNER JOIN instances_ever_flagged
    ON ping_instance_users.dim_instance_id = instances_ever_flagged.dim_instance_id
  LEFT JOIN same_user_count_duplicates
    ON ping_instance_users.dim_instance_id = same_user_count_duplicates.dim_instance_id
      AND ping_instance_users.dim_installation_id = same_user_count_duplicates.dim_installation_id
      AND ping_instance_users.dim_ping_instance_id = same_user_count_duplicates.dim_ping_instance_id
      AND ping_instance_users.ping_created_date_month = same_user_count_duplicates.ping_created_date_month
  LEFT JOIN multi_install_duplicates
    ON ping_instance_users.dim_instance_id = multi_install_duplicates.dim_instance_id
      AND ping_instance_users.dim_installation_id = multi_install_duplicates.dim_installation_id
      AND ping_instance_users.dim_ping_instance_id = multi_install_duplicates.dim_ping_instance_id
      AND ping_instance_users.ping_created_date_month = multi_install_duplicates.ping_created_date_month
)

SELECT *
FROM final
