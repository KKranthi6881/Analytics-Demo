{{ config(
    materialized='table',
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('prep_crm_opportunity','prep_crm_opportunity'),
    ('prep_crm_opportunity_daily','prep_crm_opportunity_daily'),
    ('prep_crm_attribution_touchpoint','prep_crm_attribution_touchpoint'),
    ('mpp_model_weights','marketing_progressed_pipeline_touchpoint_model_weights')
]) }}

, fct_crm_opportunity_daily_snapshot AS (
    SELECT *
    FROM {{ ref('fct_crm_opportunity_daily_snapshot', v=2) }}
)

-- Closed opportunities for MPP analysis - using prep_crm_opportunity
, closed_opps AS (
    SELECT  
        dim_crm_opportunity_id,
        arr_created_date AS pipeline_created_date,
        close_date,
        is_net_arr_pipeline_created
    FROM prep_crm_opportunity
    WHERE 1=1 
        AND is_closed = TRUE
        AND close_date BETWEEN '2024-02-01' AND '2025-06-30'
        AND net_arr > 0
        --AND report_segment IN ('LARGE', 'MID-MARKET', 'PUBSEC') -- still need to join for this
        AND dim_crm_opportunity_id = '006PL00000H1OePYAV' -- testing
)

-- Forecast history to track progression - using prep_crm_opportunity_daily
, forecast_history AS (
    SELECT DISTINCT 
        snapshot.dim_crm_opportunity_id,
        snapshot.forecast_category_name,
        snapshot.snapshot_date,
        closed_opps.pipeline_created_date,
        closed_opps.close_date,
        closed_opps.is_net_arr_pipeline_created,
        LAG(snapshot.forecast_category_name) OVER (PARTITION BY snapshot.dim_crm_opportunity_id ORDER BY snapshot.snapshot_date) AS previous_forecast,
        CASE 
            WHEN previous_forecast = 'Pipeline' AND snapshot.forecast_category_name = 'Best Case' THEN 'Pipeline to Best Case'
            WHEN previous_forecast = 'Best Case' AND snapshot.forecast_category_name = 'Commit' THEN 'Best Case to Commit'
            WHEN previous_forecast = 'Commit' AND snapshot.forecast_category_name = 'Closed' THEN 'Commit to Closed'
            WHEN previous_forecast = 'Pipeline' AND snapshot.forecast_category_name = 'Commit' THEN 'Pipeline to Commit'
            WHEN previous_forecast = 'Pipeline' AND snapshot.forecast_category_name = 'Closed' THEN 'Pipeline to Closed'
            WHEN previous_forecast = 'Best Case' AND snapshot.forecast_category_name = 'Closed' THEN 'Best Case to Closed'
            WHEN previous_forecast = 'Omitted' AND snapshot.forecast_category_name = 'Pipeline' THEN 'Omitted to Pipeline'
            WHEN previous_forecast = 'Omitted' AND snapshot.forecast_category_name = 'Best Case' THEN 'Omitted to Best Case'
            WHEN previous_forecast = 'Omitted' AND snapshot.forecast_category_name = 'Commit' THEN 'Omitted to Commit'
            WHEN previous_forecast IS NULL AND snapshot.forecast_category_name = 'Pipeline' THEN 'Initial Pipeline Creation'
            WHEN previous_forecast IS NULL AND snapshot.forecast_category_name = 'Best Case' THEN 'Initial Best Case Creation'
            WHEN previous_forecast IS NULL AND snapshot.forecast_category_name = 'Commit' THEN 'Initial Commit Creation'
            WHEN previous_forecast IN ('Best Case', 'Commit', 'Closed') AND snapshot.forecast_category_name = 'Pipeline' THEN previous_forecast || ' to Pipeline'
            WHEN previous_forecast IN ('Commit', 'Closed') AND snapshot.forecast_category_name = 'Best Case' THEN previous_forecast || ' to Best Case'
            WHEN previous_forecast = 'Closed' AND snapshot.forecast_category_name = 'Commit' THEN 'Closed to Commit'
            WHEN previous_forecast IN ('Pipeline', 'Best Case', 'Commit', 'Closed') AND snapshot.forecast_category_name = 'Omitted' THEN previous_forecast || ' to Omitted'
            ELSE NULL
        END AS progression_type,
        -- Forward progression flag
        CASE WHEN progression_type IN (
            'Pipeline to Best Case', 'Best Case to Commit', 'Commit to Closed',
            'Pipeline to Commit', 'Pipeline to Closed', 'Best Case to Closed',
            'Omitted to Pipeline', 'Omitted to Best Case', 'Omitted to Commit',
            'Initial Best Case Creation', 'Initial Commit Creation')
            AND closed_opps.is_net_arr_pipeline_created = TRUE 
            THEN TRUE
            ELSE FALSE 
        END AS forward_progression_flag
    FROM prep_crm_opportunity_daily snapshot
    INNER JOIN closed_opps
        ON snapshot.dim_crm_opportunity_id = closed_opps.dim_crm_opportunity_id
)

-- First progression date calculation
, opportunity_base AS (
    SELECT 
        dim_crm_opportunity_id,
        pipeline_created_date,
        close_date,
        MIN(snapshot_date) AS first_forecast_progression_date
    FROM forecast_history
    WHERE forward_progression_flag = TRUE 
    GROUP BY ALL 
)

-- Touchpoint data with MPP calculations
, touchpoint_mpp_base AS (
    SELECT 
        tp.touchpoint_id AS dim_crm_touchpoint_id,
        tp.opportunity_id AS dim_crm_opportunity_id,
        tp.dim_crm_person_id,
        tp.bizible_touchpoint_date,
        tp.touchpoint_offer_type,
        tp.bizible_marketing_channel,
        
        -- Opportunity progression data
        opp_base.first_forecast_progression_date,
        
        -- Days from touchpoint to first progression
        DATEDIFF(DAY, tp.bizible_touchpoint_date, opp_base.first_forecast_progression_date) AS touchpoint_to_first_progression_days,
        
                -- DEBUG: Add individual condition checks
        CASE WHEN DATEDIFF(DAY, tp.bizible_touchpoint_date, opp_base.first_forecast_progression_date) <= 90 THEN TRUE ELSE FALSE END AS debug_days_condition,
        CASE WHEN tp.bizible_touchpoint_date > opp_base.pipeline_created_date THEN TRUE ELSE FALSE END AS debug_pipeline_condition,  
        CASE WHEN tp.bizible_touchpoint_date < opp_base.close_date THEN TRUE ELSE FALSE END AS debug_close_condition,
        opp_base.pipeline_created_date as debug_pipeline_date,
        opp_base.close_date as debug_close_date,

        -- MPP touchpoint flag
        CASE WHEN DATEDIFF(DAY, tp.bizible_touchpoint_date, opp_base.first_forecast_progression_date) <= 90 
            AND tp.bizible_touchpoint_date > opp_base.pipeline_created_date 
            AND tp.bizible_touchpoint_date < opp_base.close_date 
            THEN TRUE 
            ELSE FALSE 
        END AS is_mpp_touchpoint_flag,
        
        -- Base MPP weight (0.12 + model weight)
        COALESCE(mpp_model_weights.model_weight, 0) + 0.12 AS base_mpp_weight,
        
        -- Get forecast stage at touchpoint time
        forecast_snap.forecast_category_name AS touchpoint_forecast_stage
        
    FROM prep_crm_attribution_touchpoint tp
    INNER JOIN opportunity_base opp_base
        ON tp.opportunity_id = opp_base.dim_crm_opportunity_id
    LEFT JOIN mpp_model_weights
        ON tp.touchpoint_offer_type = mpp_model_weights.touchpoint_offer_type
    -- Join to get forecast stage at touchpoint time
    LEFT JOIN prep_crm_opportunity_daily forecast_snap
        ON tp.opportunity_id = forecast_snap.dim_crm_opportunity_id
        AND tp.bizible_touchpoint_date::DATE = forecast_snap.snapshot_date
    WHERE tp.is_deleted = FALSE
)

-- Normalize MPP weights per opportunity
, mpp_final AS (
    SELECT 
        dim_crm_touchpoint_id,
        dim_crm_opportunity_id,
        dim_crm_person_id,
        bizible_touchpoint_date,
        touchpoint_offer_type,
        bizible_marketing_channel,
        first_forecast_progression_date,
        touchpoint_to_first_progression_days,
        is_mpp_touchpoint_flag,
        touchpoint_forecast_stage,

        -- to be removed once testing complete
        debug_days_condition,
        debug_pipeline_condition,  
        debug_close_condition,
        debug_pipeline_date,
        debug_close_date,
        
        -- Sum of all MPP weights for this opportunity (only for MPP touchpoints)
        SUM(CASE WHEN is_mpp_touchpoint_flag THEN base_mpp_weight ELSE 0 END) 
            OVER (PARTITION BY dim_crm_opportunity_id) AS total_opp_mpp_weight,
            
        -- MPP opportunity flag - opportunity level flag if any touchpoint qualifies
        MAX(is_mpp_touchpoint_flag) 
            OVER (PARTITION BY dim_crm_opportunity_id) AS is_mpp_opportunity_flag,
            
        -- Normalized MPP model weight
        CASE 
            WHEN is_mpp_touchpoint_flag AND total_opp_mpp_weight > 0 
            THEN base_mpp_weight / NULLIF(total_opp_mpp_weight, 0)
            ELSE 0 
        END AS mpp_model_weight

    FROM touchpoint_mpp_base
)

SELECT * 
FROM mpp_final