{{ config(materialized='table') }}

{{ simple_cte([
    ('dim_date', 'dim_date'),
    ('mart_crm_attribution_touchpoint', 'mart_crm_attribution_touchpoint'),
    ('mart_crm_opportunity_daily_snapshot', 'mart_crm_opportunity_daily_snapshot'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('mart_crm_account', 'mart_crm_account')
]) }}

, current_date_values AS (
  --Get current date values to be used across all rows
  SELECT
    current_date_actual - 1                         AS current_date_actual,
    current_day_of_fiscal_quarter_normalised - 1    AS current_day_of_fiscal_quarter,
    current_day_of_fiscal_year - 1                  AS current_day_of_fiscal_year
  FROM dim_date
  WHERE date_day = CURRENT_DATE

),

snapshot_dates AS (
  --Snapshot on the is_third_business_day_of_fiscal_quarter for final previous quarter's numbers.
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

mgp_opportunities AS (
  --Get MGP flag from attribution touchpoint (distinct needed to handle touchpoint grain)
  SELECT DISTINCT
    dim_crm_opportunity_id,
    is_mgp_opportunity
  FROM mart_crm_attribution_touchpoint
  WHERE is_mgp_opportunity = TRUE

),

opportunity_snapshot_base AS (

  SELECT
    mart_crm_opportunity_daily_snapshot.dim_crm_opportunity_id,
    mart_crm_opportunity_daily_snapshot.sales_qualified_source_name,
    mart_crm_opportunity_daily_snapshot.order_type,
    mart_crm_opportunity_daily_snapshot.is_net_arr_pipeline_created_snapshot,
    mart_crm_opportunity_daily_snapshot.opportunity_category,
    mart_crm_opportunity_daily_snapshot.crm_business_dev_rep_id,
    mart_crm_opportunity_daily_snapshot.crm_sales_dev_rep_id,
    mart_crm_opportunity_daily_snapshot.stage_name,
    mart_crm_opportunity_daily_snapshot.is_sao,
    mart_crm_opportunity_daily_snapshot.stage_1_discovery_date,
    mart_crm_opportunity_daily_snapshot.new_logo_count,
    mart_crm_opportunity_daily_snapshot.net_arr,
    mart_crm_opportunity_daily_snapshot.current_fiscal_quarter_name_fy,
    mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name,
    mart_crm_opportunity_daily_snapshot.pipeline_created_date,
    mart_crm_opportunity_daily_snapshot.pipeline_created_month,
    mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_year,
    dim_date.date_day                         AS pipeline_created_date_day,
    dim_date.day_of_fiscal_quarter_normalised AS pipeline_created_day_of_fiscal_quarter_normalised,
    dim_date.day_of_fiscal_year_normalised    AS pipeline_created_day_of_fiscal_year_normalised
  FROM mart_crm_opportunity_daily_snapshot
  INNER JOIN snapshot_dates
    ON mart_crm_opportunity_daily_snapshot.snapshot_date = snapshot_dates.date_day
  LEFT JOIN dim_date
    ON mart_crm_opportunity_daily_snapshot.pipeline_created_date = dim_date.date_day
  WHERE snapshot_dates.fiscal_quarter_name_fy = mart_crm_opportunity_daily_snapshot.pipeline_created_fiscal_quarter_name

)

SELECT
  mart_crm_opportunity.dim_crm_account_id,
  mart_crm_account.bdr_prospecting_status,
  mart_crm_opportunity.dim_crm_opportunity_id,
  -- As the opportunity can appear multiple times if the pipeline_created_date has changed, for any New Logo Counts etc we need to add the opp_row_num 
  -- to the filtering to avoid double counting when it comes to bookings (based on live data in the model) 
  -- Counting the opportunities by opportunity_id for pipeline reporting is still correct based on Sales Analytics POV. 
  ROW_NUMBER() OVER (
    PARTITION BY mart_crm_opportunity.dim_crm_opportunity_id 
    ORDER BY close_date DESC
  )                                                                                                                                      AS opp_row_num,
  mart_crm_opportunity.sales_accepted_date,
  mart_crm_opportunity.sales_accepted_fiscal_quarter_name,
  stage_1_date.day_of_fiscal_quarter_normalised                                                                                          AS sao_day_of_fiscal_quarter,
  stage_1_date.day_of_fiscal_year_normalised                                                                                             AS sao_day_of_fiscal_year,
  stage_1_date.fiscal_quarters_ago                                                                                                       AS sao_fiscal_quarters_ago,
  pipeline_date.day_of_fiscal_quarter_normalised                                                                                         AS pipeline_day_of_fiscal_quarter,
  pipeline_date.day_of_fiscal_year_normalised                                                                                            AS pipeline_day_of_fiscal_year,
  pipeline_date.fiscal_quarters_ago                                                                                                      AS pipeline_fiscal_quarters_ago,
  mart_crm_opportunity.stage_0_pending_acceptance_date,
  mart_crm_opportunity.stage_0_pending_acceptance_month,
  mart_crm_opportunity.stage_0_pending_acceptance_fiscal_quarter_name,
  mart_crm_opportunity.stage_1_discovery_date,
  mart_crm_opportunity.stage_1_discovery_month,
  mart_crm_opportunity.stage_1_discovery_fiscal_quarter_name,
  mart_crm_opportunity.stage_2_scoping_date,
  mart_crm_opportunity.stage_2_scoping_month,
  mart_crm_opportunity.stage_2_scoping_fiscal_quarter_name,
  mart_crm_opportunity.stage_3_technical_evaluation_date,
  mart_crm_opportunity.stage_3_technical_evaluation_month,
  mart_crm_opportunity.stage_3_technical_evaluation_fiscal_quarter_name,
  -- The logic below is needed for edge cases when we are pulling the opportunity that already has had a snapshot created (changing ARR created date)
  -- Without this, the pipeline actuals for the current quarter would be lower than in mart_crm_opportunity as 
  -- the model would pull the values from the snapshot. 
  IFF(
    mart_crm_opportunity.pipeline_created_fiscal_quarter_name = opportunity_snapshot_base.current_fiscal_quarter_name_fy,
    mart_crm_opportunity.pipeline_created_date,
    NULL
  )                                                                                                                                       AS current_quarter_pipeline_created_date,
  IFF(
    mart_crm_opportunity.pipeline_created_fiscal_quarter_name = opportunity_snapshot_base.current_fiscal_quarter_name_fy,
    mart_crm_opportunity.pipeline_created_month,
    NULL
  )                                                                                                                                       AS current_quarter_pipeline_created_month,
  IFF(
    mart_crm_opportunity.pipeline_created_fiscal_quarter_name = opportunity_snapshot_base.current_fiscal_quarter_name_fy,
    mart_crm_opportunity.pipeline_created_fiscal_quarter_name,
    NULL
  )                                                                                                                                       AS current_quarter_pipeline_created_fiscal_quarter_name,
  IFF(
    mart_crm_opportunity.pipeline_created_fiscal_quarter_name = opportunity_snapshot_base.current_fiscal_quarter_name_fy,
    mart_crm_opportunity.pipeline_created_fiscal_year,
    NULL
  )                                                                                                                                       AS current_quarter_pipeline_created_fiscal_year,
  COALESCE(
    current_quarter_pipeline_created_date,
    opportunity_snapshot_base.pipeline_created_date,
    mart_crm_opportunity.pipeline_created_date
  )                                                                                                                                       AS pipeline_created_date,
  COALESCE(
    current_quarter_pipeline_created_month,
    opportunity_snapshot_base.pipeline_created_month,
    mart_crm_opportunity.pipeline_created_month
  )                                                                                                                                       AS pipeline_created_month,
  COALESCE(
    current_quarter_pipeline_created_fiscal_quarter_name,
    opportunity_snapshot_base.pipeline_created_fiscal_quarter_name,
    mart_crm_opportunity.pipeline_created_fiscal_quarter_name
  )                                                                                                                                       AS pipeline_created_fiscal_quarter_name,
  COALESCE(
    current_quarter_pipeline_created_fiscal_year,
    opportunity_snapshot_base.pipeline_created_fiscal_year,
    mart_crm_opportunity.pipeline_created_fiscal_year
  )                                                                                                                                       AS pipeline_created_fiscal_year,
  mart_crm_opportunity.days_in_1_discovery,
  mart_crm_opportunity.days_in_sao,
  mart_crm_opportunity.days_since_last_activity,
  IFNULL(opportunity_snapshot_base.sales_qualified_source_name, mart_crm_opportunity.sales_qualified_source_name)                         AS sales_qualified_source_name,
  mart_crm_opportunity.report_segment,
  IFNULL(opportunity_snapshot_base.order_type, mart_crm_opportunity.order_type)                                                           AS order_type,
  CASE
    WHEN IFNULL(opportunity_snapshot_base.order_type, mart_crm_opportunity.order_type) = '2. New - Connected'
      THEN '3. Growth'
    ELSE IFNULL(opportunity_snapshot_base.order_type, mart_crm_opportunity.order_type)
  END                                                                                                                                     AS order_type_grouped,
  mart_crm_opportunity.report_geo,
  mart_crm_opportunity.report_region,
  mart_crm_opportunity.report_area,
  mart_crm_opportunity.report_geo_pubsec_segment,
  mart_crm_opportunity.parent_crm_account_geo_pubsec_segment,
  mart_crm_opportunity.report_role_level_1,
  mart_crm_opportunity.report_role_level_2,
  mart_crm_opportunity.report_role_level_3,
  mart_crm_opportunity.pipe_council_grouping,
  mart_crm_opportunity.parent_crm_account_territory,
  mart_crm_opportunity.parent_crm_account_sales_segment,
  mart_crm_opportunity.parent_crm_account_geo,
  mart_crm_opportunity.parent_crm_account_region,
  mart_crm_opportunity.parent_crm_account_area,
  mart_crm_opportunity.deal_path_name,
  mart_crm_opportunity.created_date                                                                                                      AS opp_created_date,
  mart_crm_opportunity.close_date,
  close_date.day_of_fiscal_quarter_normalised                                                                                            AS close_day_of_fiscal_quarter,
  close_date.day_of_fiscal_year_normalised                                                                                               AS close_day_of_fiscal_year,
  close_date.fiscal_quarter_name_fy                                                                                                      AS close_fiscal_quarter_name,
  close_date.fiscal_quarters_ago                                                                                                         AS close_fiscal_quarters_ago,
  close_date.fiscal_year                                                                                                                 AS close_fiscal_year,
  current_date_values.current_date_actual,
  current_date_values.current_day_of_fiscal_quarter,
  current_date_values.current_day_of_fiscal_year,
  CASE 
    WHEN opp_row_num = 1 
      THEN IFNULL(opportunity_snapshot_base.new_logo_count, mart_crm_opportunity.new_logo_count)
      ELSE 0 
  END                                                                                                                                    AS new_logo_count,
  IFNULL(opportunity_snapshot_base.opportunity_category, mart_crm_opportunity.opportunity_category)                                      AS opportunity_category,
  IFNULL(opportunity_snapshot_base.stage_name, mart_crm_opportunity.stage_name)                                                          AS stage_name,
  mart_crm_opportunity.stage_name                                                                                                        AS stage_name_live,
  mart_crm_opportunity.product_category,
  mart_crm_opportunity.product_details,
  mart_crm_opportunity.products_purchased,
  mart_crm_opportunity.crm_account_focus_account,
  IFNULL(opportunity_snapshot_base.is_sao, mart_crm_opportunity.is_sao)                                                                  AS is_sao,  
  mart_crm_opportunity.is_booked_net_arr,
  mart_crm_opportunity.is_net_arr_closed_deal,
  IFNULL(opportunity_snapshot_base.is_net_arr_pipeline_created_snapshot, mart_crm_opportunity.is_net_arr_pipeline_created)               AS is_net_arr_pipeline_created,
  mart_crm_opportunity.is_eligible_age_analysis,
  mart_crm_opportunity.is_eligible_open_pipeline,
  mgp_opportunities.is_mgp_opportunity,
  mart_crm_opportunity.crm_business_dev_rep_id,                                                                                          
  mart_crm_opportunity.crm_sales_dev_rep_id,                                                                                              
  mart_crm_account.bdr_next_steps,
  mart_crm_account.bdr_account_research,
  mart_crm_account.bdr_account_strategy,
  mart_crm_account.account_bdr_assigned_user_role,
  mart_crm_account.bdr_recycle_date,
  mart_crm_account.actively_working_start_date,
  CASE
    WHEN mart_crm_opportunity.new_logo_count <> 0
      AND mart_crm_opportunity.is_booked_net_arr = TRUE
      AND mart_crm_opportunity.sales_qualified_source_name = 'SDR Generated'
      AND mart_crm_opportunity.opportunity_category != 'Credit'
      AND opp_row_num = 1
      THEN mart_crm_opportunity.new_logo_count
    ELSE 0
  END                                                                                                                                     AS is_sdr_first_order_booked_deal,
  CASE
    WHEN mart_crm_opportunity.crm_business_dev_rep_id IS NOT NULL
      THEN 'BDR'
    WHEN mart_crm_opportunity.crm_sales_dev_rep_id IS NOT NULL
      THEN 'SDR'
  END                                                                                                                                     AS sales_dev_bdr_or_sdr,
  COALESCE(
    opportunity_snapshot_base.crm_business_dev_rep_id,
    opportunity_snapshot_base.crm_sales_dev_rep_id,
    mart_crm_opportunity.crm_business_dev_rep_id,
    mart_crm_opportunity.crm_sales_dev_rep_id
  )                                                                                                                                       AS sdr_bdr_user_id,
  CASE
    WHEN IFNULL(opportunity_snapshot_base.opportunity_category, mart_crm_opportunity.opportunity_category) IN ('Standard', 'Ramp Deal', 'Internal Correction', 'Contract Reset/Ramp Deal')
      AND IFNULL(opportunity_snapshot_base.stage_name, mart_crm_opportunity.stage_name) NOT IN ('10-Duplicate','9-Unqualified','0-Pending Acceptance')
      AND IFNULL(opportunity_snapshot_base.stage_1_discovery_date, mart_crm_opportunity.stage_1_discovery_date) IS NOT NULL
      AND sdr_bdr_user_id IS NOT NULL
      THEN TRUE
    ELSE FALSE
  END                                                                                                                                     AS is_sales_dev_qualified_opportunity,
  CASE
    WHEN IFNULL(opportunity_snapshot_base.opportunity_category, mart_crm_opportunity.opportunity_category) != 'Credit'
      AND IFNULL(opportunity_snapshot_base.is_net_arr_pipeline_created_snapshot, mart_crm_opportunity.is_net_arr_pipeline_created) = 1
      AND IFNULL(opportunity_snapshot_base.sales_qualified_source_name, mart_crm_opportunity.sales_qualified_source_name) = 'SDR Generated'
      THEN TRUE
    ELSE FALSE
  END                                                                                                                                     AS is_sales_dev_pipeline_created,
  CASE
    WHEN is_sales_dev_qualified_opportunity = TRUE
      THEN mart_crm_opportunity.dim_crm_opportunity_id
  END                                                                                                                                     AS sales_accepted_opportunity_id,
  CASE
    WHEN IFNULL(opportunity_snapshot_base.is_net_arr_pipeline_created_snapshot, mart_crm_opportunity.is_net_arr_pipeline_created) = 1
      THEN mart_crm_opportunity.dim_crm_opportunity_id
  END                                                                                                                                     AS pipeline_opportunity_id,
  CASE
    WHEN mart_crm_opportunity.crm_sales_dev_rep_id IS NOT NULL
      AND is_sales_dev_qualified_opportunity = TRUE
      THEN mart_crm_opportunity.dim_crm_opportunity_id
  END                                                                                                                                     AS sdr_sao_id,
  CASE
    WHEN mart_crm_opportunity.crm_business_dev_rep_id IS NOT NULL
      AND mart_crm_opportunity.new_logo_count = 1
      AND is_sales_dev_qualified_opportunity = TRUE
      THEN mart_crm_opportunity.dim_crm_opportunity_id
  END                                                                                                                                     AS bdr_first_order_sao_id,
  CASE
    WHEN is_sdr_first_order_booked_deal != 0
      THEN mart_crm_opportunity.dim_crm_opportunity_id
  END                                                                                                                                     AS sdr_fo_booked_opportunity_id,
  CASE
    WHEN mart_crm_opportunity.crm_business_dev_rep_id IS NOT NULL
      AND is_sales_dev_qualified_opportunity = TRUE
      THEN mart_crm_opportunity.net_arr_stage_1
  END                                                                                                                                     AS bdr_stage_1_net_arr,
  CASE
    WHEN mart_crm_opportunity.crm_business_dev_rep_id IS NOT NULL
      AND is_sales_dev_qualified_opportunity = TRUE
      THEN mart_crm_opportunity.xdr_net_arr_stage_3
  END                                                                                                                                     AS bdr_stage_3_net_arr,
  CASE
    WHEN IFNULL(opportunity_snapshot_base.is_net_arr_pipeline_created_snapshot, mart_crm_opportunity.is_net_arr_pipeline_created) = 1
      THEN IFNULL(opportunity_snapshot_base.net_arr, mart_crm_opportunity.net_arr)
    ELSE 0
  END                                                                                                                                     AS pipeline_net_arr,
  CASE
    WHEN new_logo_count != 0 
    AND opp_row_num = 1 
    AND mart_crm_opportunity.is_booked_net_arr = TRUE
    THEN mart_crm_opportunity.net_arr
  END                                                                                                                                     AS first_order_booked_net_arr,
  IFF(opp_row_num = 1, mart_crm_opportunity.net_arr,0)                                                                                    AS net_arr_live, 
  mart_crm_opportunity.net_arr_stage_1,
  mart_crm_opportunity.xdr_net_arr_stage_1,
  mart_crm_opportunity.xdr_net_arr_stage_3
FROM mart_crm_opportunity
CROSS JOIN current_date_values
LEFT JOIN mgp_opportunities
  ON mart_crm_opportunity.dim_crm_opportunity_id = mgp_opportunities.dim_crm_opportunity_id
LEFT JOIN opportunity_snapshot_base
  ON mart_crm_opportunity.dim_crm_opportunity_id = opportunity_snapshot_base.dim_crm_opportunity_id
LEFT JOIN dim_date AS stage_1_date
  ON mart_crm_opportunity.stage_1_discovery_date = stage_1_date.date_day
LEFT JOIN dim_date AS pipeline_date
  ON COALESCE( -- logic from above to cover the edge case when the snapshot already exists for CQ pipeline
    current_quarter_pipeline_created_date,
    opportunity_snapshot_base.pipeline_created_date,
    mart_crm_opportunity.pipeline_created_date
  ) = pipeline_date.date_day
LEFT JOIN dim_date AS close_date
  ON mart_crm_opportunity.close_date = close_date.date_day
LEFT JOIN mart_crm_account
  ON mart_crm_opportunity.dim_crm_account_id = mart_crm_account.dim_crm_account_id
WHERE COALESCE(
    current_quarter_pipeline_created_date,
    opportunity_snapshot_base.pipeline_created_date,
    mart_crm_opportunity.pipeline_created_date
  ) >= '2023-02-01'
  OR mart_crm_opportunity.close_date >= '2023-02-01'