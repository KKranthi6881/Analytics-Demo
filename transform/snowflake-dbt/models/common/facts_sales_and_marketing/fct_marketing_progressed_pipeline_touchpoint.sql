{{ config(
    tags=["mnpi_exception"]
) }}

{{ simple_cte([
    ('prep_crm_opportunity','prep_crm_opportunity'),
    ('prep_crm_opportunity_daily','prep_crm_opportunity_daily'),
    ('prep_crm_attribution_touchpoint','prep_crm_attribution_touchpoint'),
    ('prep_crm_user_hierarchy','prep_crm_user_hierarchy'),
    ('mpp_model_weights','marketing_progressed_pipeline_touchpoint_model_weights')
]) }},

-- Create stage rank mapping with higher numbers for further progressions
stage_ranks AS (
  SELECT
    OBJECT_CONSTRUCT(
      'Omitted', 0,
      'Pipeline', 1,
      'Best Case', 2,
      'Commit', 3,
      'Closed', 4
    ) AS rank_map
),

closed_opps AS (
  SELECT
    prep_crm_opportunity.dim_crm_opportunity_id,
    prep_crm_opportunity.arr_created_date AS pipeline_created_date,
    prep_crm_opportunity.close_date,
    prep_crm_opportunity.is_net_arr_pipeline_created
  FROM prep_crm_opportunity
  LEFT JOIN prep_crm_user_hierarchy
    ON prep_crm_opportunity.dim_crm_current_account_set_hierarchy_sk = prep_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  WHERE prep_crm_opportunity.is_closed = TRUE
    AND prep_crm_opportunity.close_date BETWEEN '2024-02-01' AND '2025-06-30'
    AND prep_crm_opportunity.net_arr > 0
    AND prep_crm_user_hierarchy.crm_user_sales_segment IN ('LARGE', 'MID-MARKET', 'PUBSEC')
),

forecast_snapshots_for_closed_opps AS (
  SELECT
    prep_crm_opportunity_daily.dim_crm_opportunity_id,
    prep_crm_opportunity_daily.forecast_category_name,
    prep_crm_opportunity_daily.snapshot_date,
    closed_opps.pipeline_created_date,
    closed_opps.close_date,
    closed_opps.is_net_arr_pipeline_created
  FROM prep_crm_opportunity_daily
  INNER JOIN closed_opps
    ON prep_crm_opportunity_daily.dim_crm_opportunity_id = closed_opps.dim_crm_opportunity_id
),

forecasts_with_computed_fields AS (
  SELECT
    forecast_snapshots_for_closed_opps.dim_crm_opportunity_id,
    forecast_snapshots_for_closed_opps.forecast_category_name,
    forecast_snapshots_for_closed_opps.snapshot_date,
    forecast_snapshots_for_closed_opps.pipeline_created_date,
    forecast_snapshots_for_closed_opps.close_date,
    forecast_snapshots_for_closed_opps.is_net_arr_pipeline_created,
    LAG(forecast_snapshots_for_closed_opps.forecast_category_name) OVER (PARTITION BY forecast_snapshots_for_closed_opps.dim_crm_opportunity_id ORDER BY forecast_snapshots_for_closed_opps.snapshot_date) AS previous_forecast,
    COALESCE(GET(stage_ranks.rank_map, previous_forecast), -1)::INT                                                                                                                                        AS prev_rank,
    GET(stage_ranks.rank_map, forecast_snapshots_for_closed_opps.forecast_category_name)::INT                                                                                                              AS curr_rank,

    -- Forward progression flag using rank fields
    COALESCE ((previous_forecast IS NULL AND curr_rank >= 2) -- Initial Best Case or Commit
    OR (prev_rank >= 0 AND curr_rank > prev_rank), FALSE)                                                                                                                                                  AS forward_progression_flag

  FROM forecast_snapshots_for_closed_opps
  CROSS JOIN stage_ranks
),

-- Filter to only forward progressions and calculate first progression date
opportunity_base AS (
  SELECT
    dim_crm_opportunity_id,
    pipeline_created_date,
    close_date,
    MIN(snapshot_date) AS first_forecast_progression_date
  FROM forecasts_with_computed_fields
  WHERE forward_progression_flag = TRUE
    AND is_net_arr_pipeline_created = TRUE
  GROUP BY ALL
),

-- Touchpoint data with MPP calculations
touchpoint_mpp_base AS (
  SELECT
    prep_crm_attribution_touchpoint.touchpoint_id                                                                    AS dim_crm_touchpoint_id,
    prep_crm_attribution_touchpoint.opportunity_id                                                                   AS dim_crm_opportunity_id,
    prep_crm_attribution_touchpoint.dim_crm_person_id,
    prep_crm_attribution_touchpoint.bizible_touchpoint_date,
    prep_crm_attribution_touchpoint.touchpoint_offer_type,
    prep_crm_attribution_touchpoint.bizible_marketing_channel,

    -- Opportunity progression data
    opp_base.first_forecast_progression_date,

    -- Days from touchpoint to first progression
    DATEDIFF(DAY, prep_crm_attribution_touchpoint.bizible_touchpoint_date, opp_base.first_forecast_progression_date) AS touchpoint_to_first_progression_days,

    -- MPP touchpoint flag
    COALESCE (DATEDIFF(DAY, prep_crm_attribution_touchpoint.bizible_touchpoint_date, opp_base.first_forecast_progression_date) <= 90
    AND prep_crm_attribution_touchpoint.bizible_touchpoint_date > opp_base.pipeline_created_date
    AND prep_crm_attribution_touchpoint.bizible_touchpoint_date < opp_base.close_date, FALSE)                        AS is_mpp_touchpoint_flag,

    -- Base MPP weight (0.12 + model weight)
    COALESCE(mpp_model_weights.model_weight, 0) + 0.12                                                               AS base_mpp_weight,

    -- Get forecast stage at touchpoint time
    COALESCE(prep_crm_opportunity_daily.forecast_category_name, 'null - prior to opportunity creation')              AS touchpoint_forecast_stage
  FROM prep_crm_attribution_touchpoint
  INNER JOIN opportunity_base AS opp_base
    ON prep_crm_attribution_touchpoint.opportunity_id = opp_base.dim_crm_opportunity_id
  LEFT JOIN mpp_model_weights
    ON prep_crm_attribution_touchpoint.touchpoint_offer_type = mpp_model_weights.touchpoint_offer_type
    -- Join to get forecast stage at touchpoint time
  LEFT JOIN prep_crm_opportunity_daily
    ON prep_crm_attribution_touchpoint.opportunity_id = prep_crm_opportunity_daily.dim_crm_opportunity_id
      AND prep_crm_attribution_touchpoint.bizible_touchpoint_date::DATE = prep_crm_opportunity_daily.snapshot_date
  WHERE prep_crm_attribution_touchpoint.is_deleted = FALSE
),

-- Normalize MPP weights per opportunity
mpp_final AS (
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
    END                                          AS mpp_model_weight
  FROM touchpoint_mpp_base
)

SELECT *
FROM mpp_final
