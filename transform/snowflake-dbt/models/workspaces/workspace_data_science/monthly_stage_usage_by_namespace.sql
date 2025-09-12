{{
    config(
        materialized='incremental',
        unique_key='primary_key',        
        snowflake_warehouse=generate_warehouse_name('XL')
    )
}}


-- Pre-aggregate metrics by stage/section/tier to reduce data volume
WITH 

source_metrics AS (
  SELECT *
  FROM {{ ref('prep_saas_flattened_metrics') }}
),

dim_ping_metric AS (
  SELECT *
  FROM {{ ref('dim_ping_metric') }}
),

base_metrics AS (
    SELECT 
        source_metrics.snapshot_month,
        source_metrics.dim_namespace_id,
        source_metrics.ping_date,
        source_metrics.metrics_path,
        source_metrics.metrics_value,
        dim_ping_metric.stage_name,
        dim_ping_metric.section_name,
        dim_ping_metric.tier,
        dim_ping_metric.time_frame
    FROM source_metrics
    INNER JOIN dim_ping_metric
        ON source_metrics.metrics_path = dim_ping_metric.metrics_path
    WHERE source_metrics.metrics_path LIKE '%usage_activity_by_stage%'
        AND dim_ping_metric.metrics_status = 'active'
        {% if is_incremental() %}
        AND source_metrics.snapshot_month >= (SELECT MAX(snapshot_month) FROM {{ this }})
        {% endif %}
),

-- Apply deduplication logic after join but before aggregation
deduplicated_metrics AS (
    SELECT *
    FROM base_metrics
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY dim_namespace_id, snapshot_month, metrics_path
        ORDER BY ping_date DESC
    ) = 1
),

-- Aggregate by stage, section, tier, and time_frame
aggregated_metrics AS (
    SELECT 
        snapshot_month,
        dim_namespace_id,
        stage_name,
        section_name,
        tier,
        time_frame,
        ARRAY_UNIQUE_AGG(metrics_path) as metrics_paths,
        ARRAY_SIZE(metrics_paths) AS feature_count,
        SUM(metrics_value) as feature_sum
    FROM deduplicated_metrics
    GROUP BY 1,2,3,4,5,6
),

-- Pivot aggregated data using conditional aggregation
pivoted_data AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['snapshot_month', 'dim_namespace_id']) }} AS primary_key,
        snapshot_month,
        dim_namespace_id,

        -- NUMBER OF FEATURES USED BY PRODUCT STAGE
        COALESCE(SUM(CASE WHEN stage_name = 'plan' AND time_frame = 'all' THEN feature_count END), 0) AS stage_plan_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'plan' AND time_frame = '28d' THEN feature_count END), 0) AS stage_plan_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name = 'create' AND time_frame = 'all' THEN feature_count END), 0) AS stage_create_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'create' AND time_frame = '28d' THEN feature_count END), 0) AS stage_create_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name = 'verify' AND time_frame = 'all' THEN feature_count END), 0) AS stage_verify_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'verify' AND time_frame = '28d' THEN feature_count END), 0) AS stage_verify_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name = 'package' AND time_frame = 'all' THEN feature_count END), 0) AS stage_package_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'package' AND time_frame = '28d' THEN feature_count END), 0) AS stage_package_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name = 'monitor' AND time_frame = 'all' THEN feature_count END), 0) AS stage_monitor_alltime_features, -- Stage has been moved to "analytics" so it is blank. Will be deprecated at a later date
        COALESCE(SUM(CASE WHEN stage_name = 'monitor' AND time_frame = '28d' THEN feature_count END), 0) AS stage_monitor_28days_features, -- Stage has been moved to "analytics" so it is blank. Will be deprecated at a later date

        COALESCE(SUM(CASE WHEN stage_name = 'analytics' AND time_frame = 'all' THEN feature_count END), 0) AS stage_analytics_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'analytics' AND time_frame = '28d' THEN feature_count END), 0) AS stage_analytics_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name IN ('application_security_testing' ,'security_risk_management') AND time_frame = 'all' THEN feature_count END), 0) AS stage_secure_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name IN ('application_security_testing' ,'security_risk_management') AND time_frame = '28d' THEN feature_count END), 0) AS stage_secure_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name = 'govern' AND time_frame = 'all' THEN feature_count END), 0) AS stage_govern_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'govern' AND time_frame = '28d' THEN feature_count END), 0) AS stage_govern_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name = 'deploy' AND time_frame = 'all' THEN feature_count END), 0) AS stage_deploy_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'deploy' AND time_frame = '28d' THEN feature_count END), 0) AS stage_deploy_28days_features,
        
        COALESCE(SUM(CASE WHEN stage_name = 'foundations' AND time_frame = 'all' THEN feature_count END), 0) AS stage_foundations_alltime_features,
        COALESCE(SUM(CASE WHEN stage_name = 'foundations' AND time_frame = '28d' THEN feature_count END), 0) AS stage_foundations_28days_features,

        -- NUMBER OF FEATURES USED BY PRODUCT SECTION
        COALESCE(SUM(CASE WHEN section_name = 'dev' AND time_frame = 'all' THEN feature_count END), 0) AS section_dev_alltime_features,
        COALESCE(SUM(CASE WHEN section_name = 'dev' AND time_frame = '28d' THEN feature_count END), 0) AS section_dev_28days_features,
        
        COALESCE(SUM(CASE WHEN section_name = 'sec' AND time_frame = 'all' THEN feature_count END), 0) AS section_sec_alltime_features,
        COALESCE(SUM(CASE WHEN section_name = 'sec' AND time_frame = '28d' THEN feature_count END), 0) AS section_sec_28days_features,
        
        COALESCE(SUM(CASE WHEN section_name = 'ci' AND time_frame = 'all' THEN feature_count END), 0) AS section_ci_alltime_features,
        COALESCE(SUM(CASE WHEN section_name = 'ci' AND time_frame = '28d' THEN feature_count END), 0) AS section_ci_28days_features,
        
        COALESCE(SUM(CASE WHEN section_name = 'cd' AND time_frame = 'all' THEN feature_count END), 0) AS section_cd_alltime_features,
        COALESCE(SUM(CASE WHEN section_name = 'cd' AND time_frame = '28d' THEN feature_count END), 0) AS section_cd_28days_features,
        
        COALESCE(SUM(CASE WHEN section_name = 'core_platform' AND time_frame = 'all' THEN feature_count END), 0) AS section_core_platform_alltime_features,
        COALESCE(SUM(CASE WHEN section_name = 'core_platform' AND time_frame = '28d' THEN feature_count END), 0) AS section_core_platform_28days_features,
        
        COALESCE(SUM(CASE WHEN section_name = 'analytics' AND time_frame = 'all' THEN feature_count END), 0) AS section_analytics_alltime_features,
        COALESCE(SUM(CASE WHEN section_name = 'analytics' AND time_frame = '28d' THEN feature_count END), 0) AS section_analytics_28days_features,

        -- NUMBER OF FEATURES USED BY PRODUCT TIER
        COALESCE(SUM(CASE WHEN CONTAINS(tier, 'free') AND time_frame = 'all' THEN feature_count END), 0) AS tier_free_alltime_features,
        COALESCE(SUM(CASE WHEN CONTAINS(tier, 'free') AND time_frame = '28d' THEN feature_count END), 0) AS tier_free_28days_features,
        
        COALESCE(SUM(CASE WHEN CONTAINS(tier, 'premium') AND NOT CONTAINS(tier, 'free') AND time_frame = 'all' THEN feature_count END), 0) AS tier_premium_alltime_features,
        COALESCE(SUM(CASE WHEN CONTAINS(tier, 'premium') AND NOT CONTAINS(tier, 'free') AND time_frame = '28d' THEN feature_count END), 0) AS tier_premium_28days_features,
        
        COALESCE(SUM(CASE WHEN CONTAINS(tier, 'ultimate') AND NOT CONTAINS(tier, 'premium') AND time_frame = 'all' THEN feature_count END), 0) AS tier_ultimate_alltime_features,
        COALESCE(SUM(CASE WHEN CONTAINS(tier, 'ultimate') AND NOT CONTAINS(tier, 'premium') AND time_frame = '28d' THEN feature_count END), 0) AS tier_ultimate_28days_features,

        -- NUMBER OF TIMES FEATURES ARE USED BY STAGE
        COALESCE(SUM(CASE WHEN stage_name = 'plan' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_plan_alltime_feature_sum,
        COALESCE(SUM(CASE WHEN stage_name = 'create' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_create_alltime_feature_sum,
        COALESCE(SUM(CASE WHEN stage_name = 'verify' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_verify_alltime_feature_sum,
        COALESCE(SUM(CASE WHEN stage_name = 'package' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_package_alltime_feature_sum,
        COALESCE(SUM(CASE WHEN stage_name = 'monitor' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_monitor_alltime_features_sum, -- Stage has been moved to "analytics" so it is blank. Will be deprecated at a later date
        COALESCE(SUM(CASE WHEN stage_name = 'analytics' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_analytics_alltime_features_sum,
        COALESCE(SUM(CASE WHEN stage_name IN ('application_security_testing' ,'security_risk_management') AND time_frame = 'all' THEN feature_sum END), 0) AS stage_secure_alltime_feature_sum,
        COALESCE(SUM(CASE WHEN stage_name = 'govern' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_govern_alltime_feature_sum,
        COALESCE(SUM(CASE WHEN stage_name = 'deploy' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_deploy_alltime_feature_sum,
        COALESCE(SUM(CASE WHEN stage_name = 'foundations' AND time_frame = 'all' THEN feature_sum END), 0) AS stage_foundations_alltime_feature_sum,

        -- TOTAL FOR PERCENTAGE CALCULATIONS
        SUM(CASE WHEN time_frame = 'all' THEN feature_sum END) AS all_stages_alltime_feature_sum

    FROM aggregated_metrics
    GROUP BY 1,2,3
),

-- Calculate derived metrics and window functions
final_calculations AS (
    SELECT 
        *,
        
        -- FEATURE USE SHARE BY STAGE
        ROUND(DIV0(stage_plan_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_plan_alltime_share_pct,
        ROUND(DIV0(stage_create_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_create_alltime_share_pct,
        ROUND(DIV0(stage_verify_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_verify_alltime_share_pct,
        ROUND(DIV0(stage_package_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_package_alltime_share_pct,
        ROUND(DIV0(stage_monitor_alltime_features_sum, all_stages_alltime_feature_sum), 4) AS stage_monitor_alltime_share_pct,
        ROUND(DIV0(stage_analytics_alltime_features_sum, all_stages_alltime_feature_sum), 4) AS stage_analytics_alltime_share_pct,
        ROUND(DIV0(stage_secure_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_secure_alltime_share_pct,
        ROUND(DIV0(stage_govern_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_govern_alltime_share_pct,
        ROUND(DIV0(stage_deploy_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_deploy_alltime_share_pct,
        ROUND(DIV0(stage_foundations_alltime_feature_sum, all_stages_alltime_feature_sum), 4) AS stage_foundations_alltime_share_pct

    FROM pivoted_data
)

SELECT
    primary_key,
    snapshot_month,
    dim_namespace_id,
    
    -- Feature counts
    stage_plan_alltime_features,
    stage_plan_28days_features,
    stage_create_alltime_features,
    stage_create_28days_features,
    stage_verify_alltime_features,
    stage_verify_28days_features,
    stage_package_alltime_features,
    stage_package_28days_features,
    stage_monitor_alltime_features,
    stage_monitor_28days_features,
    stage_analytics_alltime_features,
    stage_analytics_28days_features,
    stage_secure_alltime_features,
    stage_secure_28days_features,
    stage_govern_alltime_features,
    stage_govern_28days_features,
    stage_deploy_alltime_features,
    stage_deploy_28days_features,
    stage_foundations_alltime_features,
    stage_foundations_28days_features,
    
    -- Section features
    section_dev_alltime_features,
    section_dev_28days_features,
    section_sec_alltime_features,
    section_sec_28days_features,
    section_ci_alltime_features,
    section_ci_28days_features,
    section_cd_alltime_features,
    section_cd_28days_features,
    section_core_platform_alltime_features,
    section_core_platform_28days_features,
    section_analytics_alltime_features,
    section_analytics_28days_features,
    
    -- Tier features
    tier_free_alltime_features,
    tier_free_28days_features,
    tier_premium_alltime_features,
    tier_premium_28days_features,
    tier_ultimate_alltime_features,
    tier_ultimate_28days_features,
    
    -- Feature sums
    stage_plan_alltime_feature_sum,
    stage_create_alltime_feature_sum,
    stage_verify_alltime_feature_sum,
    stage_package_alltime_feature_sum,
    stage_monitor_alltime_features_sum,
    stage_analytics_alltime_features_sum,
    stage_secure_alltime_feature_sum,
    stage_govern_alltime_feature_sum,
    stage_deploy_alltime_feature_sum,
    stage_foundations_alltime_feature_sum,
    all_stages_alltime_feature_sum,
    
    -- Share percentages
    stage_plan_alltime_share_pct,
    stage_create_alltime_share_pct,
    stage_verify_alltime_share_pct,
    stage_package_alltime_share_pct,
    stage_monitor_alltime_share_pct,
    stage_analytics_alltime_share_pct,
    stage_secure_alltime_share_pct,
    stage_govern_alltime_share_pct,
    stage_deploy_alltime_share_pct,
    stage_foundations_alltime_share_pct,
    
    -- MOST USED STAGE ALL TIME
    CASE GREATEST(
        stage_plan_alltime_share_pct,
        stage_create_alltime_share_pct,
        stage_verify_alltime_share_pct,
        stage_package_alltime_share_pct,
        stage_monitor_alltime_share_pct,
        stage_analytics_alltime_share_pct,
        stage_secure_alltime_share_pct,
        stage_govern_alltime_share_pct,
        stage_deploy_alltime_share_pct,
        stage_foundations_alltime_share_pct
    )
        WHEN stage_plan_alltime_share_pct THEN 'plan'
        WHEN stage_create_alltime_share_pct THEN 'create'
        WHEN stage_verify_alltime_share_pct THEN 'verify'
        WHEN stage_package_alltime_share_pct THEN 'package'
        WHEN stage_monitor_alltime_share_pct THEN 'monitor'
        WHEN stage_analytics_alltime_share_pct THEN 'analytics'
        WHEN stage_secure_alltime_share_pct THEN 'secure'
        WHEN stage_govern_alltime_share_pct THEN 'govern'
        WHEN stage_deploy_alltime_share_pct THEN 'deploy'
        WHEN stage_foundations_alltime_share_pct THEN 'foundations'
        ELSE 'none'
    END AS stage_most_used_alltime,
    
    -- TOTAL MONTHS USED BY STAGES (using window functions on aggregated data)
    CASE WHEN stage_plan_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_plan_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_plan_months_used,
    
    CASE WHEN stage_create_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_create_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_create_months_used,
    
    CASE WHEN stage_verify_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_verify_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_verify_months_used,
    
    CASE WHEN stage_package_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_package_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_package_months_used,
    
    CASE WHEN stage_monitor_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_monitor_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_monitor_months_used,

    CASE WHEN stage_analytics_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_analytics_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_analytics_months_used,
    
    CASE WHEN stage_secure_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_secure_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_secure_months_used,
    
    CASE WHEN stage_govern_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_govern_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_govern_months_used,
    
    CASE WHEN stage_deploy_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_deploy_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_deploy_months_used,
    
    CASE WHEN stage_foundations_28days_features = 0 THEN 0
        ELSE ROW_NUMBER() OVER (
            PARTITION BY dim_namespace_id, CASE WHEN stage_foundations_28days_features > 0 THEN 1 END
            ORDER BY snapshot_month
        )
    END AS stage_foundations_months_used

FROM final_calculations
