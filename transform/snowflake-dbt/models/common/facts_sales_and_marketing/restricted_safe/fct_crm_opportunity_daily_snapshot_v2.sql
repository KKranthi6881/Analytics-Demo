{{ config(
    materialized="incremental",
    unique_key="crm_opportunity_snapshot_id",
    on_schema_change="sync_all_columns"
) }}

{{ simple_cte([
    ('prep_sales_qualified_source', 'prep_sales_qualified_source'),
    ('prep_order_type', 'prep_order_type'),
    ('prep_dr_partner_engagement', 'prep_dr_partner_engagement'),
    ('prep_deal_path', 'prep_deal_path'),
    ('prep_alliance_type', 'prep_alliance_type_scd'),
    ('prep_channel_type', 'prep_channel_type'),
    ('dim_date', 'dim_date'),
    ('prep_crm_user', 'prep_crm_user'),
    ('prep_crm_user_hierarchy', 'prep_crm_user_hierarchy'),
    ('prep_crm_account', 'prep_crm_account'),
    ('map_crm_account', 'map_crm_account'),
    ('prep_sales_segment', 'prep_sales_segment')
]) }},

opportunities AS (

    SELECT 
      *,
      -- We create the surrogate keys while only considering prep_crm_opportunity because there are ambiguous fields if we do so after joining to other models
      {{ dbt_utils.generate_surrogate_key(get_opportunity_flag_fields()) }}             AS dim_crm_opportunity_flags_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_command_plan_fields()) }}     AS dim_crm_command_plan_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_deal_fields()) }}             AS dim_crm_opportunity_deal_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_source_and_path_fields()) }}  AS dim_crm_opportunity_source_and_path_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_partner_fields()) }}          AS dim_crm_opportunity_partner_sk  
    FROM {{ref('prep_crm_opportunity')}} AS opportunities 
    WHERE is_live = 0 -- not live data because we rely on snapshots. Live data is in fct_crm_opportunity
    
    {% if is_incremental() %}

    AND opportunities.snapshot_date > (SELECT MAX(snapshot_date) FROM {{this}})

    {% endif %}

),

final AS (

  SELECT 
    -- Primary Key 
    opportunities.crm_opportunity_snapshot_id,

    -- Snapshot main fields
    opportunities.snapshot_id,
    opportunities.snapshot_date,
    opportunities.snapshot_month,
    opportunities.snapshot_fiscal_year,
    opportunities.snapshot_fiscal_quarter_name,
    opportunities.snapshot_fiscal_quarter_date,
    opportunities.snapshot_day_of_fiscal_quarter_normalised,
    opportunities.snapshot_day_of_fiscal_year_normalised,
    opportunities.snapshot_last_day_of_fiscal_quarter,

    -- Foreign Keys
    opportunities.dim_crm_opportunity_id,    
    opportunities.merged_opportunity_id                                          AS merged_crm_opportunity_id,
    opportunities.dim_parent_crm_opportunity_id,
    opportunities.duplicate_opportunity_id,
    opportunities.dim_crm_account_id,
    opportunities.dim_parent_crm_account_id,
    opportunities.dim_crm_user_id,
    opportunities.dim_crm_person_id,
    opportunities.sfdc_contact_id,
    opportunities.crm_sales_dev_rep_id,
    opportunities.crm_business_dev_rep_id,
    opportunities.record_type_id,
    opportunities.ssp_id,
    opportunities.ga_client_id,
    opportunities.dim_crm_current_account_set_hierarchy_sk,
    opportunities.contract_reset_opportunity_id,
    opportunities.invoice_number,                                                                                                                                                                                                                                       
    {{ get_keyed_nulls('prep_sales_qualified_source.dim_sales_qualified_source_id') }}   AS dim_sales_qualified_source_id,
    {{ get_keyed_nulls('prep_order_type.dim_order_type_id') }}                           AS dim_order_type_id,
    {{ get_keyed_nulls('prep_order_type_current.dim_order_type_id') }}                   AS dim_order_type_current_id,
    {{ get_keyed_nulls('prep_dr_partner_engagement.dim_dr_partner_engagement_id') }}     AS dim_dr_partner_engagement_id,
    {{ get_keyed_nulls('prep_alliance_type.dim_alliance_type_id') }}                     AS dim_alliance_type_id,
    {{ get_keyed_nulls('prep_alliance_type_current.dim_alliance_type_id') }}             AS dim_alliance_type_current_id,
    {{ get_keyed_nulls('prep_channel_type.dim_channel_type_id') }}                       AS dim_channel_type_id,
    {{ get_keyed_nulls('prep_deal_path.dim_deal_path_id') }}                             AS dim_deal_path_id,
    {{ get_keyed_nulls('map_crm_account.dim_parent_sales_segment_id,prep_sales_segment.dim_sales_segment_id') }}              AS dim_parent_sales_segment_id,
    map_crm_account.dim_parent_sales_territory_id,
    map_crm_account.dim_parent_industry_id,
    {{ get_keyed_nulls('map_crm_account.dim_account_sales_segment_id,prep_sales_segment.dim_sales_segment_id') }}             AS dim_account_sales_segment_id,
    map_crm_account.dim_account_sales_territory_id,
    map_crm_account.dim_account_industry_id,
    map_crm_account.dim_account_location_country_id,
    map_crm_account.dim_account_location_region_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_hierarchy_id') }}           AS dim_crm_opp_owner_user_hierarchy_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_business_unit_id') }}       AS dim_crm_opp_owner_business_unit_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_sales_segment_id') }}       AS dim_crm_opp_owner_sales_segment_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_geo_id') }}                 AS dim_crm_opp_owner_geo_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_region_id') }}              AS dim_crm_opp_owner_region_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_area_id') }}                AS dim_crm_opp_owner_area_stamped_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_name_id') }}           AS dim_crm_opp_owner_role_name_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_1_id') }}        AS dim_crm_opp_owner_role_level_1_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_2_id') }}        AS dim_crm_opp_owner_role_level_2_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_3_id') }}        AS dim_crm_opp_owner_role_level_3_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_4_id') }}        AS dim_crm_opp_owner_role_level_4_id,
    {{ get_keyed_nulls('prep_crm_user_hierarchy.dim_crm_user_role_level_5_id') }}        AS dim_crm_opp_owner_role_level_5_id,
    {{ get_keyed_nulls('opp_owner.dim_crm_user_hierarchy_sk') }}                        AS dim_crm_user_hierarchy_live_sk,
    {{ get_keyed_nulls('opp_owner.dim_crm_user_business_unit_id') }}                    AS dim_crm_user_business_unit_id,
    {{ get_keyed_nulls('opp_owner.dim_crm_user_sales_segment_id') }}                    AS dim_crm_user_sales_segment_id,
    {{ get_keyed_nulls('opp_owner.dim_crm_user_geo_id') }}                              AS dim_crm_user_geo_id,
    {{ get_keyed_nulls('opp_owner.dim_crm_user_region_id') }}                           AS dim_crm_user_region_id,
    {{ get_keyed_nulls('opp_owner.dim_crm_user_area_id') }}                             AS dim_crm_user_area_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_hierarchy_sk') }}                    AS dim_crm_user_hierarchy_account_user_sk,
    {{ get_keyed_nulls('account_owner.dim_crm_user_business_unit_id') }}                AS dim_crm_account_user_business_unit_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_sales_segment_id') }}                AS dim_crm_account_user_sales_segment_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_geo_id') }}                          AS dim_crm_account_user_geo_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_region_id') }}                       AS dim_crm_account_user_region_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_area_id') }}                         AS dim_crm_account_user_area_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_role_name_id') }}                    AS dim_crm_account_user_role_name_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_role_level_1_id') }}                 AS dim_crm_account_user_role_level_1_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_role_level_2_id') }}                 AS dim_crm_account_user_role_level_2_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_role_level_3_id') }}                 AS dim_crm_account_user_role_level_3_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_role_level_4_id') }}                 AS dim_crm_account_user_role_level_4_id,
    {{ get_keyed_nulls('account_owner.dim_crm_user_role_level_5_id') }}                 AS dim_crm_account_user_role_level_5_id,
    opportunities.dim_sales_qualified_source_id_simplified,
    opportunities.dim_crm_opportunity_flags_sk,
    opportunities.dim_crm_command_plan_sk,
    opportunities.dim_crm_opportunity_deal_sk,
    opportunities.dim_crm_opportunity_source_and_path_sk,
    opportunities.dim_crm_opportunity_partner_sk,
    
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_sales_segment_id, dim_crm_opp_owner_sales_segment_stamped_id)     AS dim_crm_current_account_set_sales_segment_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_geo_id, dim_crm_opp_owner_geo_stamped_id)                         AS dim_crm_current_account_set_geo_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_region_id, dim_crm_opp_owner_region_stamped_id)                   AS dim_crm_current_account_set_region_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_area_id, dim_crm_opp_owner_area_stamped_id)                       AS dim_crm_current_account_set_area_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_business_unit_id, dim_crm_opp_owner_business_unit_stamped_id)     AS dim_crm_current_account_set_business_unit_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_role_name_id, dim_crm_opp_owner_role_name_id)                     AS dim_crm_current_account_set_role_name_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_role_level_1_id, dim_crm_opp_owner_role_level_1_id)               AS dim_crm_current_account_set_role_level_1_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_role_level_2_id, dim_crm_opp_owner_role_level_2_id)               AS dim_crm_current_account_set_role_level_2_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_role_level_3_id, dim_crm_opp_owner_role_level_3_id)               AS dim_crm_current_account_set_role_level_3_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_role_level_4_id, dim_crm_opp_owner_role_level_4_id)               AS dim_crm_current_account_set_role_level_4_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year,
        dim_crm_account_user_role_level_5_id, dim_crm_opp_owner_role_level_5_id)               AS dim_crm_current_account_set_role_level_5_id,

    -- Key Process Dates
    opportunities.created_date_id,
    opportunities.created_date,
    opportunities.sales_accepted_date_id,
    opportunities.sales_accepted_date,
    opportunities.sales_qualified_date_id,
    opportunities.close_date_id,
    opportunities.close_date,
    opportunities.arr_created_date_id,
    opportunities.arr_created_date,
    opportunities.last_activity_date_id,
    opportunities.sales_last_activity_date_id,
    opportunities.subscription_start_date_id,
    opportunities.subscription_end_date_id,
    {{ get_date_id('subscription_renewal_date') }}                                     AS subscription_renewal_date_id,
    {{ get_date_id('quote_start_date') }}                                              AS quote_start_date_id,

    -- Stage info 
    opportunities.stage_name,
    opportunities.stage_name_3plus,
    opportunities.stage_name_4plus,
    opportunities.stage_category,

    -- Stage Progression Dates
    opportunities.stage_0_pending_acceptance_date_id,
    opportunities.stage_1_discovery_date_id,
    opportunities.stage_2_scoping_date_id,
    opportunities.stage_3_technical_evaluation_date_id,
    opportunities.stage_4_proposal_date_id,
    opportunities.stage_5_negotiating_date_id,
    opportunities.stage_6_awaiting_signature_date_id,
    opportunities.stage_6_closed_won_date_id,
    opportunities.stage_6_closed_lost_date_id,

    -- Stage Duration Metrics
    opportunities.days_in_0_pending_acceptance,
    opportunities.days_in_1_discovery,
    opportunities.days_in_2_scoping,
    opportunities.days_in_3_technical_evaluation,
    opportunities.days_in_4_proposal,
    opportunities.days_in_5_negotiating,
    opportunities.days_in_stage,
    opportunities.cycle_time_in_days,
    opportunities.calculated_age_in_days,
    opportunities.days_in_sao,
    opportunities.days_since_last_activity,

    -- Technical Evaluation
    opportunities.sa_tech_evaluation_close_status,
    opportunities.sa_tech_evaluation_end_date,
    opportunities.sa_tech_evaluation_start_date,
    opportunities.technical_evaluation_date_id,

    -- PTC related fields
    opportunities.ptc_predicted_arr,
    opportunities.ptc_predicted_renewal_risk_category,

    -- Financial Amounts
    opportunities.amount,
    opportunities.recurring_amount,
    opportunities.true_up_amount,
    opportunities.proserv_amount,
    opportunities.other_non_recurring_amount,
    opportunities.renewal_amount,
    opportunities.total_contract_value,
    opportunities.professional_services_value,
    opportunities.calculated_discount,

    -- ARR Metrics
    opportunities.arr,
    opportunities.arr_basis,
    opportunities.created_arr,
    opportunities.raw_net_arr,
    opportunities.net_arr,
    opportunities.net_arr_stage_1,
    opportunities.enterprise_agile_planning_net_arr,
    opportunities.duo_net_arr,
    opportunities.vsa_start_date_net_arr,
    opportunities.open_1plus_net_arr,
    opportunities.open_3plus_net_arr,
    opportunities.open_4plus_net_arr,
    opportunities.booked_net_arr,
    opportunities.positive_open_net_arr,
    opportunities.positive_booked_net_arr,
    opportunities.closed_net_arr,
    opportunities.created_and_won_same_quarter_net_arr,

    opportunities.landing_quarter_relative_to_arr_created_date,
    opportunities.landing_quarter_relative_to_snapshot_date,
    opportunities.snapshot_to_close_diff,
    opportunities.arr_created_to_close_diff,
    CASE 
      WHEN opportunities.arr_created_date >= dim_date.current_first_day_of_fiscal_quarter
        THEN opportunities.close_fiscal_quarter_name_live
      ELSE opportunities.close_fiscal_quarter_name
    END AS close_fiscal_quarter_name_for_pipegen_grouping,

    opportunities.created_arr_in_snapshot_quarter,
    opportunities.closed_won_opps_in_snapshot_quarter,
    opportunities.closed_opps_in_snapshot_quarter,
    opportunities.booked_net_arr_in_snapshot_quarter,
    opportunities.created_deals_in_snapshot_quarter,
    opportunities.cycle_time_in_days_in_snapshot_quarter,
    opportunities.booked_deal_count_in_snapshot_quarter,
    opportunities.open_1plus_net_arr_in_snapshot_quarter,
    opportunities.open_3plus_net_arr_in_snapshot_quarter,
    opportunities.open_4plus_net_arr_in_snapshot_quarter,
    opportunities.open_1plus_deal_count_in_snapshot_quarter,
    opportunities.open_3plus_deal_count_in_snapshot_quarter,
    opportunities.open_4plus_deal_count_in_snapshot_quarter,
    opportunities.positive_booked_deal_count_in_snapshot_quarter,
    opportunities.positive_booked_net_arr_in_snapshot_quarter,
    opportunities.positive_open_deal_count_in_snapshot_quarter,
    opportunities.positive_open_net_arr_in_snapshot_quarter,
    opportunities.closed_deals_in_snapshot_quarter,
    opportunities.closed_net_arr_in_snapshot_quarter,
    opportunities.created_in_snapshot_quarter_net_arr,
    opportunities.created_in_snapshot_quarter_deal_count,

    -- Deal & Logo Counts
    opportunities.new_logo_count,
    opportunities.calculated_deal_count,
    opportunities.open_1plus_deal_count,
    opportunities.open_3plus_deal_count,
    opportunities.open_4plus_deal_count,
    opportunities.booked_deal_count,
    opportunities.positive_booked_deal_count,
    opportunities.positive_open_deal_count,
    opportunities.closed_deals,
    opportunities.closed_won_opps,
    opportunities.closed_opps,
    opportunities.created_deals,

    -- Churn AND Contraction Metrics
    opportunities.churned_contraction_deal_count,
    opportunities.churned_contraction_net_arr,
    opportunities.booked_churned_contraction_deal_count,
    opportunities.booked_churned_contraction_net_arr,
    opportunities.forecasted_churn_for_clari,

    -- Incremental AND Ratio Metrics
    opportunities.incremental_acv                                                                    AS iacv,
    opportunities.net_incremental_acv                                                                AS net_iacv,
    opportunities.opportunity_based_iacv_to_net_arr_ratio,
    opportunities.segment_order_type_iacv_to_net_arr_ratio,
    opportunities.calculated_from_ratio_net_arr,
    opportunities.weighted_linear_iacv,
    opportunities.closed_buckets,
    opportunities.count_campaigns,
    opportunities.count_crm_attribution_touchpoints,

  -- SA Specific Metrics
    opportunities.number_of_sa_activity_tasks,

    -- XDR Specific Metrics
    opportunities.xdr_net_arr_stage_1,
    opportunities.xdr_net_arr_stage_3,

    -- Clari Specific Fields
    opportunities.won_arr_basis_for_clari,
    opportunities.arr_basis_for_clari,
    opportunities.override_arr_basis_clari,  

    -- Other
    opportunities.potential_seat_count

  FROM opportunities
  LEFT JOIN prep_sales_qualified_source
    ON opportunities.sales_qualified_source = prep_sales_qualified_source.sales_qualified_source_name
  LEFT JOIN prep_order_type 
    ON opportunities.order_type = prep_order_type.order_type_name
  LEFT JOIN prep_order_type AS prep_order_type_current
    ON opportunities.order_type_current = prep_order_type_current.order_type_name
  LEFT JOIN prep_dr_partner_engagement
    ON opportunities.dr_partner_engagement = prep_dr_partner_engagement.dr_partner_engagement_name
  LEFT JOIN prep_alliance_type
    ON opportunities.alliance_type = prep_alliance_type.alliance_type_name
  LEFT JOIN prep_alliance_type AS prep_alliance_type_current
    ON opportunities.alliance_type_current = prep_alliance_type_current.alliance_type_name
  LEFT JOIN prep_channel_type
    ON opportunities.channel_type = prep_channel_type.channel_type_name
  LEFT JOIN dim_date
    ON dim_date.date_id = opportunities.close_date_id
  LEFT JOIN prep_crm_user_hierarchy
    ON opportunities.dim_crm_opp_owner_stamped_hierarchy_sk = prep_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  LEFT JOIN prep_crm_account
    ON opportunities.dim_crm_account_id = prep_crm_account.dim_crm_account_id
  LEFT JOIN prep_crm_user AS opp_owner
    ON opportunities.dim_crm_user_id = opp_owner.dim_crm_user_id
  LEFT JOIN prep_crm_user AS account_owner
    ON prep_crm_account.dim_crm_user_id = account_owner.dim_crm_user_id
  LEFT JOIN map_crm_account
    ON opportunities.dim_crm_account_id = map_crm_account.dim_crm_account_id
  LEFT JOIN prep_deal_path
    ON opportunities.deal_path = prep_deal_path.deal_path_name
  LEFT JOIN prep_sales_segment
    ON opportunities.sales_segment = prep_sales_segment.sales_segment_name

)

SELECT *
FROM final
