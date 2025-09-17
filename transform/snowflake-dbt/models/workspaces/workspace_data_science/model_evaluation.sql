{{ config(
     materialized = "incremental",
     unique_key=['run_id', 'model_name', 'model_version', 'sub_model', 'score_date', 'metric_type', 'metric_group'],
     on_schema_change='append_new_columns',
     tags=["mnpi_exception"],
     merge_exclude_columns=['created_at']
) }}

WITH 

-- Get Evaluation Periods
scoring_windows AS (
    SELECT 
        run_id, 
        model_name,
        sub_model,
        model_version,
        score_date,
        model_configuration:f1_threshold AS f1_threshold,
        
        -- Eventually want to replace this with values for the model found in the model_configuration field just like f1_threshold
        -- Fall back to hardcoded values when no value is found in the model_configuration field
        CASE 
            WHEN model_configuration:eval_unit IS NOT NULL THEN model_configuration:eval_unit
            WHEN model_name = 'Propensity to Expand' THEN 3
            WHEN model_name = 'Propensity to Churn/Contract' THEN 6
            WHEN model_name = 'Propensity to Purchase - Free' THEN 6
            WHEN model_name = 'Propensity to Purchase - Trials' THEN 40
            WHEN model_name = 'Propensity to Purchase - SM Free' THEN 6
            WHEN model_name = 'Propensity to Purchase - Leads' THEN 6

        END AS eval_unit,
             
        CASE 
            WHEN model_configuration:eval_period IS NOT NULL THEN model_configuration:eval_period
            WHEN model_name = 'Propensity to Expand' THEN 'month'
            WHEN model_name = 'Propensity to Churn/Contract' THEN 'month'
            WHEN model_name = 'Propensity to Purchase - Free' THEN 'month'
            WHEN model_name = 'Propensity to Purchase - Trials' THEN 'day'
            WHEN model_name = 'Propensity to Purchase - SM Free' THEN 'month'
            WHEN model_name = 'Propensity to Purchase - Leads' THEN 'month'

        END AS eval_period,
             
        CASE 
            WHEN eval_period = 'month' THEN DATEADD('month', eval_unit, score_date)
            WHEN eval_period = 'day' THEN DATEADD('day', eval_unit, score_date)
            WHEN eval_period = 'week' THEN DATEADD('week', eval_unit, score_date)
            WHEN eval_period = 'year' THEN DATEADD('year', eval_unit, score_date)
        END AS evaluation_end_date,
        
        CASE
            WHEN CURRENT_DATE > evaluation_end_date THEN 
                DATE_TRUNC('month', DATEADD('month', -1, evaluation_end_date))
            ELSE 
                DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE))
        END AS evaluation_arr_month,
        
        CASE
            WHEN CURRENT_DATE > evaluation_end_date THEN 'Complete'
            ELSE 'Partial'
        END AS evaluation_status,
        
        CASE
            WHEN evaluation_status = 'Complete' THEN evaluation_end_date
            ELSE DATEADD('DAY', -1, CURRENT_DATE)
        END AS current_evaluation_date
        
    FROM {{ ref('model_scoring_summary_source') }}
    
    WHERE model_name IN ('Propensity to Purchase - Free', 'Propensity to Purchase - Trials') AND score_date IN ('2023-12-05', '2024-05-09', '2024-11-01', '2025-08-29', '2025-05-01')
    /*
    {% if is_incremental() %}
    WHERE run_id NOT IN (
        SELECT run_id FROM {{ this }} WHERE evaluation_status = 'Complete'
        )
    {% endif %}
    */
),

/* Account-level evalulation metrics (PtE, PtC) */

-- Determine each account's ARR baseline
arr_baseline AS (
    SELECT 
        a.score_date AS baseline_date,
        b.arr_month AS baseline_arr_month,
        b.dim_crm_account_id,
        SUM(b.arr) AS prev_arr,
        MAX(parent_crm_account_sales_segment) AS account_sales_segment,
        --SUM(CASE WHEN b.product_tier_name LIKE '%Ultimate%' THEN 1 ELSE 0 END) AS prev_tier,
        --MAX(CASE WHEN b.product_tier_name LIKE '%Premium%' THEN 1 ELSE 0 END) AS is_premium_product_tier,
        --MIN(b.subscription_end_month) AS subscription_end_month
    FROM (SELECT DISTINCT score_date FROM scoring_windows WHERE model_name IN ('Propensity to Expand', 'Propensity to Churn/Contract' )) a -- Get all baseline ARR values for all needed dates for PtE and PtC
    LEFT JOIN {{ ref('mart_arr_snapshot_model') }} b
        ON b.snapshot_date = a.score_date
        AND b.arr_month = DATE_TRUNC('month', DATEADD('month', -1, a.score_date)) -- baseline ARR is always the month prior
    GROUP BY baseline_date, baseline_arr_month, dim_crm_account_id
),

-- Determine each account's ARR at the end of the evaluation period
evaluation_arr AS (
    SELECT 
        a.current_evaluation_date,
        a.evaluation_arr_month,
        b.dim_crm_account_id,
        SUM(b.arr) AS arr,
        SUM(CASE WHEN b.product_tier_name LIKE '%Ultimate%' THEN 1 ELSE 0 END) AS new_tier
    FROM (SELECT DISTINCT score_date FROM scoring_windows WHERE model_name IN ('Propensity to Expand', 'Propensity to Churn/Contract' )) a -- Get all evaluation ARR values for all needed dates for PtE and PtC
    LEFT JOIN {{ ref('mart_arr_snapshot_model') }} b
        ON b.snapshot_date = a.current_evaluation_date
        AND b.arr_month = a.evaluation_arr_month
    GROUP BY current_evaluation_date, evaluation_arr_month, dim_crm_account_id
),


/* Namespace-level evaluation metrics (PtP Trials, PtP Free) */

-- Did the namespace convert to a paid account
converted_namespaces AS (

    SELECT DISTINCT current_evaluation_date, namespace_id
    FROM (SELECT DISTINCT current_evaluation_date, evaluation_arr_month FROM scoring_windows WHERE model_name IN ('Propensity to Purchase - Free', 'Propensity to Purchase - Trials')) a
    INNER JOIN PREP.preparation.gitlab_dotcom_namespace_lineage_historical_daily b
        ON b.snapshot_day = a.current_evaluation_date
    INNER JOIN PREP.gitlab_dotcom.gitlab_dotcom_plans_source plan_info
        ON b.ultimate_parent_plan_id = plan_info.plan_id
    WHERE plan_is_paid = TRUE --Is the namespace a PAID namespace
        AND snapshot_day = a.current_evaluation_date --  on the current evaluation date
        AND namespace_id = ultimate_parent_id -- only parent accounts
        AND namespace_is_internal = FALSE -- Remove Internal Accounts 
)


-- Leaad-level evaulation metrics (PtP Leads)
-- TBD

-- Opportunity-level evaulation metrics (Oppty Forecasting)
-- TBD

-- Join ARR to score tables
joined_data AS (
    -- PTE
    SELECT
        'crm_account_id' as entity_type,
        a.crm_account_id as entity_id,
        scoring_windows.run_id, -- change to a. once populated on that table
        scoring_windows.model_name,
        a.model_version, 
        scoring_windows.sub_model, -- change to a. once populated on that table
        a.score_date,
        scoring_windows.current_evaluation_date,
        scoring_windows.evaluation_arr_month,
        scoring_windows.evaluation_status,
        scoring_windows.f1_threshold,
        a.score,
        a.decile,
        a.score_group,


        /*
        a.uptier_likely,
        CASE 
            WHEN COALESCE(c.new_tier, 0) > COALESCE(b.prev_tier, 0) THEN 'Uptiered' 
            ELSE 'Did Not Uptier' 
        END AS uptiered,
        COALESCE(b.prev_arr, 0) AS prev_arr,
        COALESCE(c.arr, 0) AS arr,
        COALESCE(b.prev_tier, 0) AS prev_tier,
        COALESCE(c.new_tier, 0) AS new_tier,
        b.is_premium_product_tier,
        b.subscription_end_month,
        CASE 
            WHEN b.prev_arr > 0 THEN (COALESCE(c.arr, 0) / b.prev_arr) - 1
            ELSE NULL 
        END AS expansion_pct,
        */

        CASE 
            WHEN b.prev_arr > 0 AND (COALESCE(c.arr, 0) / b.prev_arr) - 1 > 0.1 THEN 1 
            ELSE 0 
        END AS evaluation_outcome -- expanded_flag
    FROM {{ ref('pte_scores_source') }}   a 
    INNER JOIN scoring_windows scoring_windows
        ON a.score_date = scoring_windows.score_date -- can eventually replace these ONs with run_id and sub_model
        AND scoring_windows.model_name = 'Propensity to Expand'
        AND scoring_windows.sub_model = 'expand'
    LEFT JOIN arr_baseline b 
        ON a.crm_account_id = b.dim_crm_account_id 
        AND a.score_date = b.baseline_date
    LEFT JOIN evaluation_arr c 
        ON a.crm_account_id = c.dim_crm_account_id 
        AND scoring_windows.current_evaluation_date = c.current_evaluation_date
        AND scoring_windows.evaluation_arr_month = c.evaluation_arr_month
    WHERE b.prev_arr > 0
        AND a.score IS NOT NULL

   UNION ALL

    -- PTC
    SELECT
      'crm_account_id' as entity_type,
      a.crm_account_id as entity_id,
      scoring_windows.run_id, -- change to a. once populated on that table
      scoring_windows.model_name,
      a.model_version, 
      scoring_windows.sub_model, -- change to a. once populated on that table
      a.score_date,
      scoring_windows.current_evaluation_date,
      scoring_windows.evaluation_arr_month,
      scoring_windows.evaluation_status,
      scoring_windows.f1_threshold,
      a.score,
      a.decile,
      a.score_group,
      CASE
        WHEN b.prev_arr > 0 AND (((COALESCE(c.arr,0) / b.prev_arr) - 1 < -0.1)  OR (c.arr - b.prev_arr < -1000)) THEN 1 -- Contracted by at least 10% or $1000
        ELSE 0
      END AS evaluation_outcome -- contracted_flag
      
    FROM {{ ref('ptc_scores_source') }} a 
    LEFT JOIN arr_baseline b 
       ON a.crm_account_id = b.dim_crm_account_id 
       AND a.score_date = b.baseline_date
    INNER JOIN scoring_windows scoring_windows
       ON a.score_date = scoring_windows.score_date -- can eventually replace these ONs with run_id and sub_model
       AND scoring_windows.model_name = 'Propensity to Churn/Contract'
       AND CASE WHEN a.sub_model IS NOT NULL THEN a.sub_model 
                WHEN a.sub_model IS NULL AND b.account_sales_segment = 'SMB' THEN 'smb'
                ELSE 'non-smb' END = scoring_windows.sub_model --Prior to 2025-09-01 sub_model was not included in the scoring file
    LEFT JOIN evaluation_arr c 
      ON a.crm_account_id = c.dim_crm_account_id 
      AND scoring_windows.current_evaluation_date = c.current_evaluation_date
      AND scoring_windows.evaluation_arr_month = c.evaluation_arr_month
    WHERE b.prev_arr > 0
      AND a.score IS NOT NULL

    UNION ALL

    -- PTP Free
    SELECT
        'namespace_id' as entity_type,
        a.namespace_id as entity_id,
        scoring_windows.run_id, -- change to a. once populated on that table
        scoring_windows.model_name,
        a.model_version, 
        scoring_windows.sub_model, 
        a.score_date,
        scoring_windows.current_evaluation_date,
        NULL AS evaluation_arr_month,
        scoring_windows.evaluation_status,
        scoring_windows.f1_threshold,
        a.score,
        a.decile,
        a.score_group,
        CASE 
            WHEN c.namespace_id IS NOT NULL THEN 1 
            ELSE 0 
        END AS evaluation_outcome -- converted_flag
    FROM {{ ref('ptpf_scores_source') }}   a 
    INNER JOIN scoring_windows scoring_windows
        ON a.score_date = scoring_windows.score_date -- can eventually replace these ONs with run_id and sub_model
        AND scoring_windows.model_name = 'Propensity to Purchase - Free'
        AND scoring_windows.sub_model = CASE WHEN a.sub_model = 'ci_builds_more_than_zero_last_6mo' THEN 'CI Builds' WHEN a.sub_model = 'zero_ci_builds_last_6mo' THEN 'Zero CI Builds' END  
    LEFT JOIN converted_namespaces c 
        ON a.namespace_id = c.namespace_id 
        AND scoring_windows.current_evaluation_date = c.current_evaluation_date

    UNION ALL 
 
    -- PTP Trials
    SELECT
        'namespace_id' as entity_type,
        a.namespace_id as entity_id,
        scoring_windows.run_id, -- change to a. once populated on that table
        scoring_windows.model_name,
        a.model_version, 
        scoring_windows.sub_model, 
        a.score_date,
        scoring_windows.current_evaluation_date,
        NULL AS evaluation_arr_month,
        scoring_windows.evaluation_status,
        scoring_windows.f1_threshold,
        a.score,
        a.decile,
        a.grouping AS score_group,
        CASE 
            WHEN c.namespace_id IS NOT NULL THEN 1 
            ELSE 0 
        END AS evaluation_outcome -- converted_flag
    FROM {{ ref('ptpt_scores_source') }}   a 
    INNER JOIN scoring_windows scoring_windows
        ON a.score_date = scoring_windows.score_date -- can eventually replace these ONs with run_id and sub_model
        AND scoring_windows.model_name = 'Propensity to Purchase - Trials'
    LEFT JOIN converted_namespaces c 
        ON a.namespace_id = c.namespace_id 
        AND scoring_windows.current_evaluation_date = c.current_evaluation_date

)

, decile_lift AS (
    -- Decile metrics
    SELECT 
        run_id, model_name, model_version, sub_model, score_date, evaluation_status,
        'decile' as metric_type,
        decile::VARCHAR as metric_group,
        
        -- Performance metrics as JSON
        OBJECT_CONSTRUCT(
            'population_count', COUNT(*),
            'population_pct', COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY run_id, sub_model),
            'outcome_rate', AVG(evaluation_outcome),
            'lift', CASE WHEN SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model) > 0 
                         THEN ROUND(AVG(evaluation_outcome) / 
                                (SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model) / 
                                  SUM(COUNT(*)) OVER (PARTITION BY run_id, sub_model)) * 100, 0)
                         ELSE NULL END,
            'positive_capture_pct', SUM(evaluation_outcome) / NULLIF(SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model), 0),
            'avg_score', AVG(score),
            'median_score', MEDIAN(score),
            'min_score', MIN(score),
            'max_score', MAX(score),
            'baseline_rate', SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model) / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY run_id, sub_model), 0)
        ) as performance_metrics
        
    FROM joined_data
    GROUP BY run_id, model_name, model_version, sub_model, score_date, evaluation_status, decile
)
 
, group_lift AS (
    
    SELECT 
        run_id, model_name, model_version, sub_model, score_date, evaluation_status,
        'score_group' as metric_type,
        score_group::VARCHAR as metric_group,
        
        -- Performance metrics as JSON
        OBJECT_CONSTRUCT(
            'population_count', COUNT(*),
            'population_pct', COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY run_id, sub_model),
            'outcome_rate', AVG(evaluation_outcome),
            'lift', CASE WHEN SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model) > 0 
                    THEN ROUND(AVG(evaluation_outcome) / 
                           (SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model) / 
                             SUM(COUNT(*)) OVER (PARTITION BY run_id, sub_model)) * 100, 0)
                    ELSE NULL END,
            'positive_capture_pct', SUM(evaluation_outcome) / NULLIF(SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model), 0),
            'avg_score', AVG(score),
            'median_score', MEDIAN(score),
            'min_score', MIN(score),
            'max_score', MAX(score),
            'baseline_rate', SUM(SUM(evaluation_outcome)) OVER (PARTITION BY run_id, sub_model) / 
                 NULLIF(SUM(COUNT(*)) OVER (PARTITION BY run_id, sub_model), 0)
        ) as performance_metrics
        
    FROM joined_data
    GROUP BY run_id, model_name, model_version, sub_model, score_date, evaluation_status, score_group
)

, joined_data_with_ranks AS (
    SELECT *,
        ROW_NUMBER() OVER (PARTITION BY run_id, sub_model ORDER BY score ASC) as score_rank,
        COUNT(*) OVER (PARTITION BY run_id, sub_model) as total_records_per_run,
        SUM(evaluation_outcome) OVER (PARTITION BY run_id, sub_model) as total_pos,
        SUM(CASE WHEN evaluation_outcome = 0 THEN 1 ELSE 0 END) OVER (PARTITION BY run_id, sub_model) as total_neg
    FROM joined_data
)

, performance AS (
    SELECT 
        run_id, model_name, model_version, sub_model, score_date, evaluation_status,
        'performance' as metric_type,
        NULL as metric_group,
        
        -- Performance metrics as JSON
        OBJECT_CONSTRUCT(
            'total_records', COUNT(*),
            'true_positives', SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END),
            'false_positives', SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 0 THEN 1 ELSE 0 END),
            'false_negatives', SUM(CASE WHEN score <= f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END),
            'true_negatives', SUM(CASE WHEN score <= f1_threshold AND evaluation_outcome = 0 THEN 1 ELSE 0 END),
            'precision', CASE 
                WHEN SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                     SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 0 THEN 1 ELSE 0 END) > 0 
                THEN SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END)::FLOAT / 
                     (SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                      SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 0 THEN 1 ELSE 0 END))
                ELSE NULL 
            END::DECIMAL(10,4),
            'recall', CASE 
                WHEN SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                     SUM(CASE WHEN score <= f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) > 0 
                THEN SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END)::FLOAT / 
                     (SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                      SUM(CASE WHEN score <= f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END))
                ELSE NULL 
            END::DECIMAL(10,4),
            'accuracy', CASE 
                WHEN COUNT(*) > 0 
                THEN (SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                      SUM(CASE WHEN score <= f1_threshold AND evaluation_outcome = 0 THEN 1 ELSE 0 END))::FLOAT / COUNT(*)
                ELSE NULL 
            END::DECIMAL(10,4),
            'f1_score', CASE 
                WHEN (SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                      SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 0 THEN 1 ELSE 0 END)) > 0 AND 
                     (SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                      SUM(CASE WHEN score <= f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END)) > 0
                THEN 2.0 * SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) / 
                     (2.0 * SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END) + 
                      SUM(CASE WHEN score > f1_threshold AND evaluation_outcome = 0 THEN 1 ELSE 0 END) + 
                      SUM(CASE WHEN score <= f1_threshold AND evaluation_outcome = 1 THEN 1 ELSE 0 END))
                ELSE NULL 
            END::DECIMAL(10,4),
            'log_loss', AVG(CASE 
                WHEN evaluation_outcome = 1 THEN -LN(GREATEST(score, 0.000001))
                ELSE -LN(GREATEST(1 - score, 0.000001))
            END)::DECIMAL(10,4),
            'auc', (
                    CASE 
                        WHEN SUM(CASE WHEN evaluation_outcome = 1 THEN 1 ELSE 0 END) > 0 
                         AND SUM(CASE WHEN evaluation_outcome = 0 THEN 1 ELSE 0 END) > 0
                        THEN (
                            SUM(CASE WHEN evaluation_outcome = 1 THEN score_rank ELSE 0 END) - 
                            (SUM(CASE WHEN evaluation_outcome = 1 THEN 1 ELSE 0 END) * 
                             (SUM(CASE WHEN evaluation_outcome = 1 THEN 1 ELSE 0 END) + 1) / 2)
                        ) / (
                            SUM(CASE WHEN evaluation_outcome = 1 THEN 1 ELSE 0 END) * 
                            SUM(CASE WHEN evaluation_outcome = 0 THEN 1 ELSE 0 END)
                        )
                        ELSE NULL 
                    END
                )::DECIMAL(10,4),
            'baseline_rate', AVG(evaluation_outcome)
            ) as performance_metrics
            
    FROM joined_data_with_ranks
    GROUP BY run_id, model_name, model_version, sub_model, score_date, evaluation_status --, f1_threshold
)

, calibration AS (
    SELECT 
        a.run_id, a.model_name, a.model_version, a.sub_model, a.score_date, a.evaluation_status,
        'calibration' as metric_type,
        
        -- Create calibration bins
        CASE 
            WHEN score >= 0.0 AND score < 0.1 THEN '0.0-0.1'
            WHEN score >= 0.1 AND score < 0.2 THEN '0.1-0.2'
            WHEN score >= 0.2 AND score < 0.3 THEN '0.2-0.3'
            WHEN score >= 0.3 AND score < 0.4 THEN '0.3-0.4'
            WHEN score >= 0.4 AND score < 0.5 THEN '0.4-0.5'
            WHEN score >= 0.5 AND score < 0.6 THEN '0.5-0.6'
            WHEN score >= 0.6 AND score < 0.7 THEN '0.6-0.7'
            WHEN score >= 0.7 AND score < 0.8 THEN '0.7-0.8'
            WHEN score >= 0.8 AND score < 0.9 THEN '0.8-0.9'
            WHEN score >= 0.9 AND score <= 1.0 THEN '0.9-1.0'
        END as metric_group,
                
        -- Performance metrics as JSON
        OBJECT_CONSTRUCT(
            'sample_count', COUNT(*),
            'avg_predicted_prob', (AVG(score))::DECIMAL(10,4),
            'actual_frequency', (AVG(evaluation_outcome))::DECIMAL(10,4),
            'baseline_frequency', (MAX(b.prediction_baseline:distribution[metric_group]))::DECIMAL(10,4),
            'bin_calibration_error', (ABS(AVG(score) - AVG(evaluation_outcome)))::DECIMAL(10,4),
            'bin_center', CASE metric_group
                WHEN '0.0-0.1' THEN 0.05
                WHEN '0.1-0.2' THEN 0.15
                WHEN '0.2-0.3' THEN 0.25
                WHEN '0.3-0.4' THEN 0.35
                WHEN '0.4-0.5' THEN 0.45
                WHEN '0.5-0.6' THEN 0.55
                WHEN '0.6-0.7' THEN 0.65
                WHEN '0.7-0.8' THEN 0.75
                WHEN '0.8-0.9' THEN 0.85
                WHEN '0.9-1.0' THEN 0.95
            END,
            'calibration_status', CASE 
                WHEN ABS(AVG(score) - AVG(evaluation_outcome)) >= 0.15 THEN 'Critical'
                WHEN ABS(AVG(score) - AVG(evaluation_outcome)) >= 0.075 THEN 'Warning'
                ELSE 'Healthy'
            END
        ) as performance_metrics
        
    FROM joined_data a
    LEFT JOIN prod.workspace_data_science.model_scoring_summary b
       ON a.run_id = b.run_id
    WHERE score IS NOT NULL 
      AND evaluation_status = 'Complete'
    GROUP BY a.run_id, a.model_name, a.model_version, a.sub_model, a.score_date, a.evaluation_status, metric_group
    HAVING COUNT(*) >= 10  -- Only bins with sufficient samples
)

-- Final Table
SELECT *,
    CURRENT_TIMESTAMP as created_at,
    CURRENT_TIMESTAMP as updated_at
FROM (
    SELECT * FROM decile_lift
    UNION ALL
    SELECT * FROM group_lift  
    UNION ALL
    SELECT * FROM performance
    UNION ALL
    SELECT * FROM calibration
) final_data