{{ config(materialized='table') }}

{{ simple_cte([
    ('mart_crm_attribution_touchpoint','mart_crm_attribution_touchpoint'),
    ('mart_crm_opportunity_daily_snapshot','mart_crm_opportunity_daily_snapshot'),
    ('mart_crm_opportunity','mart_crm_opportunity'),
    ('dim_date','dim_date')
]) }}

,  snapshot_dates AS (
--Snapshot on the 4th day of the current quarter for final previous quarter's numbers.
  SELECT
    date_day,
    LAG(fiscal_year, 1) OVER (ORDER BY date_day)            AS fiscal_year,
    LAG(fiscal_quarter, 1) OVER (ORDER BY date_day)         AS fiscal_quarter,
    LAG(fiscal_quarter_name_fy, 1) OVER (ORDER BY date_day) AS fiscal_quarter_name_fy
  FROM dim_date
  WHERE (
    is_third_business_day_of_fiscal_quarter = 1
    AND date_day <= current_date_actual
  )
    AND date_day BETWEEN '2023-01-31' AND CURRENT_DATE - 1
  QUALIFY LAG(fiscal_quarter_name_fy, 1) OVER (ORDER BY date_day) IS NOT NULL

),

snapshot_dates_qtd AS (
    SELECT 
    date_day,
    fiscal_year,
    fiscal_quarter,
    fiscal_quarter_name_fy
    FROM dim_date
    WHERE day_of_fiscal_quarter_normalised = current_day_of_fiscal_quarter_normalised-1
      AND date_day BETWEEN '2023-01-31' AND CURRENT_DATE - 1
      AND date_day BETWEEN '2023-01-31' AND current_first_day_of_fiscal_quarter

),

opportunity_snapshot_base AS (

  SELECT
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.order_type,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name,
    mart_crm_opportunity_daily_snapshot.pipeline_created_date,
    mart_crm_opportunity_daily_snapshot.snapshot_date,
    dim_date.date_day                         AS pipeline_created_date_day,
    dim_date.day_of_fiscal_quarter_normalised AS pipeline_created_day_of_fiscal_quarter_normalised,
    dim_date.day_of_fiscal_year_normalised    AS pipeline_created_day_of_fiscal_year_normalised,
    dim_date.fiscal_year                      AS pipeline_created_fiscal_year
  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN snapshot_dates
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = snapshot_dates.date_day
  LEFT JOIN dim_date
    ON mart_crm_opportunity_daily_snapshot.pipeline_created_date = dim_date.date_day
  WHERE snapshot_dates.fiscal_quarter_name_fy = mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name
    AND mart_crm_opportunity_daily_snapshot.dim_crm_account_id != '0014M00001kGcORQA0'  -- test account
  QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_crm_opportunity_id ORDER BY snapshot_date ASC) = 1

),

opportunity_snapshot_base_qtd AS (

  SELECT DISTINCT
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.order_type,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name,
    mart_crm_opportunity_daily_snapshot.pipeline_created_date,
    dim_date.date_day                         AS pipeline_created_date_day,
    dim_date.day_of_fiscal_quarter_normalised AS pipeline_created_day_of_fiscal_quarter_normalised,
    dim_date.day_of_fiscal_year_normalised    AS pipeline_created_day_of_fiscal_year_normalised,
    dim_date.fiscal_year                      AS pipeline_created_fiscal_year
  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN snapshot_dates_qtd
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = snapshot_dates_qtd.date_day
  LEFT JOIN dim_date
    ON mart_crm_opportunity_daily_snapshot.pipeline_created_date = dim_date.date_day
  WHERE snapshot_dates_qtd.fiscal_quarter_name_fy = mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name
    AND mart_crm_opportunity_daily_snapshot.pipeline_created_date <= snapshot_dates_qtd.date_day

),

final AS (
  SELECT 
    -- IDs
    mart_crm_opportunity.dim_crm_opportunity_id,
    mart_crm_opportunity.dim_crm_account_id,
    mart_crm_opportunity.dim_parent_crm_account_id,
    touchpoint.dim_crm_touchpoint_id,

    -- Dates
    mart_crm_opportunity.created_date,
    mart_crm_opportunity.sales_accepted_date,
    mart_crm_opportunity.pipeline_created_date,
    mart_crm_opportunity.pipeline_created_fiscal_quarter_name,
    mart_crm_opportunity.pipeline_created_fiscal_year,
    pipeline_date.day_of_fiscal_quarter_normalised         AS pipeline_created_day_of_fiscal_quarter_normalised,
    pipeline_date.day_of_fiscal_year_normalised            AS pipeline_created_day_of_fiscal_year_normalised,
    pipeline_date.current_day_of_fiscal_quarter_normalised AS current_day_of_fiscal_quarter_normalised,
    mart_crm_opportunity.close_date,
    mart_crm_opportunity.close_fiscal_quarter_name,
    touchpoint.bizible_touchpoint_date,
    opportunity_snapshot_base.snapshot_date                     AS opportunity_snapshot_date,

    -- Account Info
    mart_crm_opportunity.parent_crm_account_sales_segment,
    mart_crm_opportunity.parent_crm_account_geo,
    mart_crm_opportunity.parent_crm_account_region,
    mart_crm_opportunity.parent_crm_account_area,
    mart_crm_opportunity.crm_account_name                  AS account_name,
    mart_crm_opportunity.parent_crm_account_name,

    -- Opportunity Dimensions
    mart_crm_opportunity.new_logo_count,
    mart_crm_opportunity.opportunity_category,
    mart_crm_opportunity.subscription_type,
    mart_crm_opportunity.order_type,
    mart_crm_opportunity.sales_qualified_source_name,
    mart_crm_opportunity.stage_name,
    mart_crm_opportunity.report_segment,
    mart_crm_opportunity.report_geo,
    mart_crm_opportunity.report_area,
    mart_crm_opportunity.report_region,
    mart_crm_opportunity.parent_crm_account_geo_pubsec_segment,
    mart_crm_opportunity.report_role_level_1,
    mart_crm_opportunity.report_role_level_2,
    SPLIT_PART(mart_crm_opportunity.report_role_level_2, '_', 2)      AS report_role_level_2_clean,
    mart_crm_opportunity.report_role_level_3,
    COALESCE(
      SPLIT_PART(mart_crm_opportunity.report_role_level_3, '_', 3),
      SPLIT_PART(mart_crm_opportunity.report_role_level_2, '_', 2)
    )                                                        AS report_role_level_3_clean,
    mart_crm_opportunity.report_role_level_4,
    mart_crm_opportunity.report_role_level_5,
    mart_crm_opportunity.pipe_council_grouping,

    -- Touchpoint Dimensions
    CASE 
      WHEN mart_crm_opportunity.sales_qualified_source_name = 'SDR Generated' 
        AND touchpoint.dim_crm_touchpoint_id IS NULL
        THEN 'SDR Generated'
      WHEN mart_crm_opportunity.sales_qualified_source_name = 'Web Direct Generated' 
        AND touchpoint.dim_crm_touchpoint_id IS NULL
        THEN 'Web Direct'
      ELSE touchpoint.bizible_touchpoint_type 
    END                                                     AS bizible_touchpoint_type,
    touchpoint.bizible_integrated_campaign_grouping,
    touchpoint.touchpoint_sales_stage                       AS opp_touchpoint_sales_stage,
    CASE 
      WHEN mart_crm_opportunity.sales_qualified_source_name = 'SDR Generated' 
        AND touchpoint.dim_crm_touchpoint_id IS NULL
        THEN 'SDR Generated'
      WHEN mart_crm_opportunity.sales_qualified_source_name = 'Web Direct Generated' 
        AND touchpoint.dim_crm_touchpoint_id IS NULL
        THEN 'Web Direct'
      ELSE touchpoint.bizible_marketing_channel
    END                                                     AS bizible_marketing_channel,
    CASE 
      WHEN mart_crm_opportunity.sales_qualified_source_name = 'SDR Generated' 
        AND touchpoint.dim_crm_touchpoint_id IS NULL
        THEN 'SDR Generated.No Touchpoint'
      WHEN mart_crm_opportunity.sales_qualified_source_name = 'Web Direct Generated' 
        AND touchpoint.dim_crm_touchpoint_id IS NULL
        THEN 'Web Direct.No Touchpoint'
      ELSE touchpoint.bizible_marketing_channel_path
    END                                                     AS bizible_marketing_channel_path,
    touchpoint.marketing_review_channel_grouping,
    touchpoint.bizible_ad_campaign_name,
    touchpoint.bizible_form_url,
    touchpoint.budget_holder,
    touchpoint.campaign_rep_role_name,
    touchpoint.campaign_region,
    touchpoint.campaign_sub_region,
    touchpoint.budgeted_cost,
    touchpoint.actual_cost,
    touchpoint.utm_campaign,
    touchpoint.utm_source,
    touchpoint.utm_medium,
    touchpoint.utm_content,
    touchpoint.utm_budget,
    touchpoint.utm_allptnr,
    touchpoint.utm_partnerid,
    touchpoint.devrel_campaign_type,
    touchpoint.devrel_campaign_description,
    touchpoint.devrel_campaign_influence_type,
    touchpoint.integrated_budget_holder,
    touchpoint.type                                         AS sfdc_campaign_type,
    touchpoint.gtm_motion,
    touchpoint.account_demographics_sales_segment           AS person_sales_segment,
    touchpoint.touchpoint_offer_type,
    touchpoint.touchpoint_offer_type_grouped,
    touchpoint.is_mgp_opportunity,
    touchpoint.is_mgp_channel_based,

    -- Model Weights
    touchpoint.bizible_count_custom_model                   AS custom_model_weight,
    touchpoint.gitlab_model_weight,
    touchpoint.time_decay_model_weight,
    touchpoint.data_driven_model_weight,
    
    -- Metrics
    CASE
      WHEN 
        mart_crm_opportunity.is_net_arr_pipeline_created = 1 
      THEN 
        IFNULL(opportunity_snapshot_base.net_arr,mart_crm_opportunity.net_arr) 
    ELSE 0 
    END AS pipeline_net_arr,
    CASE
      WHEN 
        mart_crm_opportunity.is_net_arr_pipeline_created = 1 
      THEN 
        IFNULL(opportunity_snapshot_base_qtd.net_arr,mart_crm_opportunity.net_arr) 
    ELSE 0 
    END AS pipeline_net_arr_qtd,


    COALESCE(
      touchpoint.bizible_count_custom_model, 
      CASE 
        WHEN mart_crm_opportunity.sales_qualified_source_name IN ('SDR Generated', 'Web Direct Generated')
          THEN 1
        ELSE 0
      END
    )                                                       AS bizible_count_custom_model,
    pipeline_net_arr * bizible_count_custom_model        AS custom_net_arr,
    pipeline_net_arr * COALESCE(touchpoint.gitlab_model_weight, 0) 
                                                           AS gitlab_model_net_arr,
    pipeline_net_arr * COALESCE(touchpoint.time_decay_model_weight, 0) 
                                                           AS time_decay_model_net_arr,
    pipeline_net_arr * COALESCE(touchpoint.data_driven_model_weight, 0) 
                                                           AS data_driven_model_net_arr,
    
    pipeline_net_arr_qtd * bizible_count_custom_model        AS custom_net_arr_qtd,
    pipeline_net_arr_qtd * COALESCE(touchpoint.gitlab_model_weight, 0) 
                                                           AS gitlab_model_net_arr_qtd,
    pipeline_net_arr_qtd * COALESCE(touchpoint.time_decay_model_weight, 0) 
                                                           AS time_decay_model_net_arr_qtd,
    pipeline_net_arr_qtd * COALESCE(touchpoint.data_driven_model_weight, 0) 
                                                           AS data_driven_model_net_arr_qtd,
    -- Flags
    mart_crm_opportunity.is_sao,
    mart_crm_opportunity.is_won,
    mart_crm_opportunity.is_web_portal_purchase,
    mart_crm_opportunity.fpa_master_bookings_flag,
    mart_crm_opportunity.is_edu_oss,
    mart_crm_opportunity.is_net_arr_pipeline_created                 AS is_eligible_created_pipeline_flag,
    mart_crm_opportunity.is_net_arr_pipeline_created,
    mart_crm_opportunity.is_open,
    mart_crm_opportunity.is_lost,
    mart_crm_opportunity.is_closed,
    mart_crm_opportunity.is_renewal,
    mart_crm_opportunity.is_refund,
    mart_crm_opportunity.is_credit                                   AS is_credit_flag,
    mart_crm_opportunity.is_eligible_open_pipeline                   AS is_eligible_open_pipeline_flag,
    mart_crm_opportunity.is_net_arr_closed_deal                      AS is_booked_net_arr_flag,
    mart_crm_opportunity.is_eligible_age_analysis                    AS is_eligible_age_analysis_flag

  FROM mart_crm_opportunity                      
  LEFT JOIN mart_crm_attribution_touchpoint                          AS touchpoint
    ON mart_crm_opportunity.dim_crm_opportunity_id = touchpoint.dim_crm_opportunity_id
  LEFT JOIN opportunity_snapshot_base
    ON touchpoint.dim_crm_opportunity_id=opportunity_snapshot_base.dim_crm_opportunity_id
  LEFT JOIN opportunity_snapshot_base_qtd
    ON touchpoint.dim_crm_opportunity_id=opportunity_snapshot_base_qtd.dim_crm_opportunity_id
  LEFT JOIN dim_date                                        AS pipeline_date
    ON mart_crm_opportunity.pipeline_created_date = pipeline_date.date_day
  WHERE mart_crm_opportunity.pipeline_created_date BETWEEN '2023-02-01' AND CURRENT_DATE
)

SELECT *
FROM final