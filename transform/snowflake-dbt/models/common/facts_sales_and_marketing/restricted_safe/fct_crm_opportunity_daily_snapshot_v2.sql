{{ config(
    materialized="incremental",
    unique_key="crm_opportunity_snapshot_id",
    on_schema_change="sync_all_columns"
) }}

{{ simple_cte([
    ('dim_sales_qualified_source', 'dim_sales_qualified_source'),
    ('dim_order_type', 'dim_order_type'),
    ('dim_dr_partner_engagement', 'dim_dr_partner_engagement'),
    ('dim_deal_path', 'dim_deal_path'),
    ('dim_alliance_type', 'dim_alliance_type_scd'),
    ('dim_channel_type', 'dim_channel_type'),
    ('dim_date', 'dim_date'),
    ('dim_crm_user', 'dim_crm_user'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy'),
    ('dim_crm_account', 'dim_crm_account'),
    ('map_crm_account', 'map_crm_account'),
    ('dim_sales_segment', 'dim_sales_segment')
]) }},

prep_crm_opportunity AS (

    SELECT 
      *,
      -- We create the surrogate keys while only considering prep_crm_opportunity because there are ambiguous fields if we do so after joining to other models
      {{ dbt_utils.generate_surrogate_key(get_opportunity_flag_fields()) }}             AS dim_crm_opportunity_flags_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_command_plan_fields()) }}     AS dim_crm_command_plan_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_deal_fields()) }}             AS dim_crm_opportunity_deal_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_source_and_path_fields()) }}  AS dim_crm_opportunity_source_and_path_sk,
      {{ dbt_utils.generate_surrogate_key(get_opportunity_partner_fields()) }}          AS dim_crm_opportunity_partner_sk  
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 0 -- not live data because we rely on snapshots. Live data is in fct_crm_opportunity
    
    {% if is_incremental() %}

    AND dbt_updated_at >= (CURRENT_DATE - 1)

    {% endif %}
    LIMIT 10000

),

final AS (

  SELECT 
    -- Primary Key 
    prep_crm_opportunity.crm_opportunity_snapshot_id,

    -- Foreign Keys
    prep_crm_opportunity.snapshot_id,
    prep_crm_opportunity.dim_crm_opportunity_id,    
    prep_crm_opportunity.merged_opportunity_id                                          AS merged_crm_opportunity_id,
    prep_crm_opportunity.dim_parent_crm_opportunity_id,
    prep_crm_opportunity.duplicate_opportunity_id,
    prep_crm_opportunity.dim_crm_account_id,
    prep_crm_opportunity.dim_parent_crm_account_id,
    prep_crm_opportunity.dim_crm_user_id,
    prep_crm_opportunity.dim_crm_person_id,
    prep_crm_opportunity.sfdc_contact_id,
    prep_crm_opportunity.crm_sales_dev_rep_id,
    prep_crm_opportunity.crm_business_dev_rep_id,
    prep_crm_opportunity.record_type_id,
    prep_crm_opportunity.ssp_id,
    prep_crm_opportunity.ga_client_id,
    prep_crm_opportunity.dim_crm_current_account_set_hierarchy_sk,
    prep_crm_opportunity.contract_reset_opportunity_id,
    prep_crm_opportunity.invoice_number,                                                                                                                                                                                                                                       
    {{ get_keyed_nulls('dim_sales_qualified_source.dim_sales_qualified_source_id') }}   AS dim_sales_qualified_source_id,
    {{ get_keyed_nulls('dim_order_type.dim_order_type_id') }}                           AS dim_order_type_id,
    {{ get_keyed_nulls('dim_order_type_current.dim_order_type_id') }}                   AS dim_order_type_current_id,
    {{ get_keyed_nulls('dim_dr_partner_engagement.dim_dr_partner_engagement_id') }}     AS dim_dr_partner_engagement_id,
    {{ get_keyed_nulls('dim_alliance_type.dim_alliance_type_id') }}                     AS dim_alliance_type_id,
    {{ get_keyed_nulls('dim_alliance_type_current.dim_alliance_type_id') }}             AS dim_alliance_type_current_id,
    {{ get_keyed_nulls('dim_channel_type.dim_channel_type_id') }}                       AS dim_channel_type_id,
    {{ get_keyed_nulls('dim_deal_path.dim_deal_path_id') }}                             AS dim_deal_path_id,
    {{ get_keyed_nulls('map_crm_account.dim_parent_sales_segment_id,dim_sales_segment.dim_sales_segment_id') }}              AS dim_parent_sales_segment_id,
    map_crm_account.dim_parent_sales_territory_id,
    map_crm_account.dim_parent_industry_id,
    {{ get_keyed_nulls('map_crm_account.dim_account_sales_segment_id,dim_sales_segment.dim_sales_segment_id') }}             AS dim_account_sales_segment_id,
    map_crm_account.dim_account_sales_territory_id,
    map_crm_account.dim_account_industry_id,
    map_crm_account.dim_account_location_country_id,
    map_crm_account.dim_account_location_region_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_hierarchy_id') }}           AS dim_crm_opp_owner_user_hierarchy_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_business_unit_id') }}       AS dim_crm_opp_owner_business_unit_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_sales_segment_id') }}       AS dim_crm_opp_owner_sales_segment_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_geo_id') }}                 AS dim_crm_opp_owner_geo_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_region_id') }}              AS dim_crm_opp_owner_region_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_area_id') }}                AS dim_crm_opp_owner_area_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_name_id') }}           AS dim_crm_opp_owner_role_name_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_1_id') }}        AS dim_crm_opp_owner_role_level_1_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_2_id') }}        AS dim_crm_opp_owner_role_level_2_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_3_id') }}        AS dim_crm_opp_owner_role_level_3_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_4_id') }}        AS dim_crm_opp_owner_role_level_4_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_5_id') }}        AS dim_crm_opp_owner_role_level_5_id,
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
    prep_crm_opportunity.dim_sales_qualified_source_id_simplified,
    prep_crm_opportunity.dim_crm_opportunity_flags_sk,
    prep_crm_opportunity.dim_crm_command_plan_sk,
    prep_crm_opportunity.dim_crm_opportunity_deal_sk,
    prep_crm_opportunity.dim_crm_opportunity_source_and_path_sk,
    prep_crm_opportunity.dim_crm_opportunity_partner_sk,
    
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_sales_segment_id
      ELSE dim_crm_opp_owner_sales_segment_stamped_id
    END                                                                                 AS dim_crm_current_account_set_sales_segment_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_geo_id
      ELSE  dim_crm_opp_owner_geo_stamped_id
    END                                                                                 AS dim_crm_current_account_set_geo_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_region_id
      ELSE dim_crm_opp_owner_region_stamped_id
    END                                                                                 AS dim_crm_current_account_set_region_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_area_id
      ELSE dim_crm_opp_owner_area_stamped_id
    END                                                                                 AS dim_crm_current_account_set_area_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_business_unit_id
      ELSE dim_crm_opp_owner_business_unit_stamped_id
    END                                                                                 AS dim_crm_current_account_set_business_unit_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_role_name_id
      ELSE dim_crm_opp_owner_role_name_id
    END                                                                                 AS dim_crm_current_account_set_role_name_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_role_level_1_id
      ELSE dim_crm_opp_owner_role_level_1_id
    END                                                                                 AS dim_crm_current_account_set_role_level_1_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_role_level_2_id
      ELSE dim_crm_opp_owner_role_level_2_id
    END                                                                                 AS dim_crm_current_account_set_role_level_2_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_role_level_3_id
      ELSE dim_crm_opp_owner_role_level_3_id
    END                                                                                 AS dim_crm_current_account_set_role_level_3_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_role_level_4_id
      ELSE dim_crm_opp_owner_role_level_4_id
    END                                                                                 AS dim_crm_current_account_set_role_level_4_id,
    CASE
      WHEN close_fiscal_year < dim_date.current_fiscal_year
        THEN dim_crm_account_user_role_level_5_id
      ELSE dim_crm_opp_owner_role_level_5_id
    END                                                                                 AS dim_crm_current_account_set_role_level_5_id,

    -- Key Process Dates
    created_date_id,
    prep_crm_opportunity.created_date,
    sales_accepted_date_id,
    prep_crm_opportunity.sales_accepted_date,
    sales_qualified_date_id,
    close_date_id,
    prep_crm_opportunity.close_date,
    arr_created_date_id,
    prep_crm_opportunity.arr_created_date,
    last_activity_date_id,
    sales_last_activity_date_id,
    subscription_start_date_id,
    subscription_end_date_id,
    {{ get_date_id('subscription_renewal_date') }}                                     AS subscription_renewal_date_id,
    {{ get_date_id('quote_start_date') }}                                              AS quote_start_date_id,

    -- Stage info 
    stage_name,
    stage_name_3plus,
    stage_name_4plus,
    stage_category,

    -- Stage Progression Dates
    stage_0_pending_acceptance_date_id,
    stage_1_discovery_date_id,
    stage_2_scoping_date_id,
    stage_3_technical_evaluation_date_id,
    stage_4_proposal_date_id,
    stage_5_negotiating_date_id,
    stage_6_awaiting_signature_date_id,
    stage_6_closed_won_date_id,
    stage_6_closed_lost_date_id,

    -- Stage Duration Metrics
    days_in_0_pending_acceptance,
    days_in_1_discovery,
    days_in_2_scoping,
    days_in_3_technical_evaluation,
    days_in_4_proposal,
    days_in_5_negotiating,
    days_in_stage,
    cycle_time_in_days,
    calculated_age_in_days,
    days_in_sao,
    days_since_last_activity,

    -- Technical Evaluation
    sa_tech_evaluation_close_status,
    sa_tech_evaluation_end_date,
    sa_tech_evaluation_start_date,
    technical_evaluation_date_id,

    -- PTC related fields
    ptc_predicted_arr,
    ptc_predicted_renewal_risk_category,

    -- Financial Amounts
    amount,
    recurring_amount,
    true_up_amount,
    proserv_amount,
    other_non_recurring_amount,
    renewal_amount,
    total_contract_value,
    professional_services_value,
    calculated_discount,

    -- ARR Metrics
    arr,
    arr_basis,
    created_arr,
    raw_net_arr,
    net_arr,
    net_arr_stage_1,
    enterprise_agile_planning_net_arr,
    duo_net_arr,
    vsa_start_date_net_arr,
    open_1plus_net_arr,
    open_3plus_net_arr,
    open_4plus_net_arr,
    booked_net_arr,
    positive_open_net_arr,
    positive_booked_net_arr,
    closed_net_arr,
    created_and_won_same_quarter_net_arr,

    prep_crm_opportunity.landing_quarter_relative_to_arr_created_date,
    prep_crm_opportunity.landing_quarter_relative_to_snapshot_date,
    prep_crm_opportunity.snapshot_to_close_diff,
    prep_crm_opportunity.arr_created_to_close_diff,
    CASE 
      WHEN prep_crm_opportunity.arr_created_date >= dim_date.current_first_day_of_fiscal_quarter
        THEN prep_crm_opportunity.close_fiscal_quarter_name_live
      ELSE prep_crm_opportunity.close_fiscal_quarter_name
    END AS close_fiscal_quarter_name_for_pipegen_grouping,

    prep_crm_opportunity.created_arr_in_snapshot_quarter,
    prep_crm_opportunity.closed_won_opps_in_snapshot_quarter,
    prep_crm_opportunity.closed_opps_in_snapshot_quarter,
    prep_crm_opportunity.booked_net_arr_in_snapshot_quarter,
    prep_crm_opportunity.created_deals_in_snapshot_quarter,
    prep_crm_opportunity.cycle_time_in_days_in_snapshot_quarter,
    prep_crm_opportunity.booked_deal_count_in_snapshot_quarter,
    prep_crm_opportunity.open_1plus_net_arr_in_snapshot_quarter,
    prep_crm_opportunity.open_3plus_net_arr_in_snapshot_quarter,
    prep_crm_opportunity.open_4plus_net_arr_in_snapshot_quarter,
    prep_crm_opportunity.open_1plus_deal_count_in_snapshot_quarter,
    prep_crm_opportunity.open_3plus_deal_count_in_snapshot_quarter,
    prep_crm_opportunity.open_4plus_deal_count_in_snapshot_quarter,
    prep_crm_opportunity.positive_booked_deal_count_in_snapshot_quarter,
    prep_crm_opportunity.positive_booked_net_arr_in_snapshot_quarter,
    prep_crm_opportunity.positive_open_deal_count_in_snapshot_quarter,
    prep_crm_opportunity.positive_open_net_arr_in_snapshot_quarter,
    prep_crm_opportunity.closed_deals_in_snapshot_quarter,
    prep_crm_opportunity.closed_net_arr_in_snapshot_quarter,
    prep_crm_opportunity.created_in_snapshot_quarter_net_arr,
    prep_crm_opportunity.created_in_snapshot_quarter_deal_count,

    -- Deal & Logo Counts
    new_logo_count,
    calculated_deal_count,
    open_1plus_deal_count,
    open_3plus_deal_count,
    open_4plus_deal_count,
    booked_deal_count,
    positive_booked_deal_count,
    positive_open_deal_count,
    closed_deals,
    closed_won_opps,
    closed_opps,
    created_deals,

    -- Churn AND Contraction Metrics
    churned_contraction_deal_count,
    churned_contraction_net_arr,
    booked_churned_contraction_deal_count,
    booked_churned_contraction_net_arr,
    forecasted_churn_for_clari,

    -- Incremental AND Ratio Metrics
    incremental_acv                                                                    AS iacv,
    net_incremental_acv                                                                AS net_iacv,
    opportunity_based_iacv_to_net_arr_ratio,
    segment_order_type_iacv_to_net_arr_ratio,
    calculated_from_ratio_net_arr,
    weighted_linear_iacv,
    closed_buckets,
    count_campaigns,
    count_crm_attribution_touchpoints,

  -- SA Specific Metrics
    number_of_sa_activity_tasks,

    -- XDR Specific Metrics
    xdr_net_arr_stage_1,
    xdr_net_arr_stage_3,

    -- Clari Specific Fields
    won_arr_basis_for_clari,
    arr_basis_for_clari,
    override_arr_basis_clari,  

    -- Other
    potential_seat_count

  FROM prep_crm_opportunity
  LEFT JOIN dim_sales_qualified_source
    ON prep_crm_opportunity.sales_qualified_source = dim_sales_qualified_source.sales_qualified_source_name
  LEFT JOIN dim_order_type 
    ON prep_crm_opportunity.order_type = dim_order_type.order_type_name
  LEFT JOIN dim_order_type AS dim_order_type_current
    ON prep_crm_opportunity.order_type_current = dim_order_type_current.order_type_name
  LEFT JOIN dim_dr_partner_engagement
    ON prep_crm_opportunity.dr_partner_engagement = dim_dr_partner_engagement.dr_partner_engagement_name
  LEFT JOIN dim_alliance_type
    ON prep_crm_opportunity.alliance_type = dim_alliance_type.alliance_type_name
  LEFT JOIN dim_alliance_type AS dim_alliance_type_current
    ON prep_crm_opportunity.alliance_type_current = dim_alliance_type_current.alliance_type_name
  LEFT JOIN dim_channel_type
    ON prep_crm_opportunity.channel_type = dim_channel_type.channel_type_name
  LEFT JOIN dim_date
    ON dim_date.date_id = prep_crm_opportunity.close_date_id
  LEFT JOIN dim_crm_user_hierarchy
    ON prep_crm_opportunity.dim_crm_opp_owner_stamped_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  LEFT JOIN dim_crm_account
    ON prep_crm_opportunity.dim_crm_account_id = dim_crm_account.dim_crm_account_id
  LEFT JOIN dim_crm_user AS opp_owner
    ON prep_crm_opportunity.dim_crm_user_id = opp_owner.dim_crm_user_id
  LEFT JOIN dim_crm_user AS account_owner
    ON dim_crm_account.dim_crm_user_id = account_owner.dim_crm_user_id
  LEFT JOIN map_crm_account
    ON prep_crm_opportunity.dim_crm_account_id = map_crm_account.dim_crm_account_id
  LEFT JOIN dim_deal_path
    ON prep_crm_opportunity.deal_path = dim_deal_path.deal_path_name
  LEFT JOIN dim_sales_segment
    ON prep_crm_opportunity.sales_segment = dim_sales_segment.sales_segment_name

)

SELECT *
FROM final
