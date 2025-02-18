{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([

    ('dim_crm_account', 'dim_crm_account'),
    ('dim_sales_qualified_source', 'dim_sales_qualified_source'),
    ('dim_order_type','dim_order_type'),
    ('dim_dr_partner_engagement', 'dim_dr_partner_engagement'),
    ('dim_date', 'dim_date'),
    ('dim_deal_path', 'dim_deal_path'),
    ('dim_alliance_type', 'dim_alliance_type_scd'),
    ('dim_channel_type','dim_channel_type'),
    ('sales_rep', 'dim_crm_user'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy')

]) }},

prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = TRUE

), final AS (

  SELECT 

    -- Primary Key & snapshot ID
    prep_crm_opportunity.crm_opportunity_snapshot_id,
    prep_crm_opportunity.snapshot_id,

    -- Foreign Keys
    prep_crm_opportunity.dim_crm_opportunity_id,    
    prep_crm_opportunity.merged_opportunity_id                                                                                                AS merged_crm_opportunity_id,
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
    {{ dbt_utils.generate_surrogate_key([
        'cp_partner','cp_paper_process','cp_help','cp_review_notes','cp_use_cases','cp_champion','cp_close_plan',
        'cp_decision_criteria','cp_decision_process','cp_economic_buyer','cp_identify_pain','cp_metrics','cp_risks',
        'cp_value_driver','cp_why_do_anything_at_all','cp_why_gitlab','cp_why_now','cp_score'
    ]) }}                                                                                                                                     AS dim_crm_command_plan_sk,
    {{ dbt_utils.generate_surrogate_key([
        'is_live','is_won','valid_deal_count','is_closed','is_edu_oss','is_ps_opp','is_sao','is_win_rate_calc',
        'is_net_arr_pipeline_created','is_net_arr_closed_deal','is_new_logo_first_order','is_closed_won',
        'is_web_portal_purchase','is_stage_1_plus','is_stage_3_plus','is_stage_4_plus','is_lost','is_open','is_active',
        'is_risky','is_credit','is_renewal','is_refund','is_deleted','is_duplicate','is_excluded_from_pipeline_created',
        'is_contract_reset','is_comp_new_logo_override','is_eligible_open_pipeline','is_eligible_asp_analysis',
        'is_eligible_age_analysis','is_eligible_churn_contraction','is_booked_net_arr','is_downgrade','critical_deal_flag',
        'is_abm_tier_sao','is_abm_tier_closed_won','competitors_other_flag','competitors_gitlab_core_flag',
        'competitors_none_flag','competitors_github_enterprise_flag','competitors_bitbucket_server_flag',
        'competitors_unknown_flag','competitors_github_flag','competitors_gitlab_flag','competitors_jenkins_flag',
        'competitors_azure_devops_flag','competitors_svn_flag','competitors_bitbucket_flag','competitors_atlassian_flag',
        'competitors_perforce_flag','competitors_visual_studio_flag','competitors_azure_flag',
        'competitors_amazon_code_commit_flag','competitors_circleci_flag','competitors_bamboo_flag','competitors_aws_flag'
    ]) }}                                                                                                                                     AS dim_crm_opportunity_flags_sk,
    {{ dbt_utils.generate_surrogate_key([
        'deal_path','opportunity_deal_size','deal_category','deal_group','deal_size','calculated_deal_size',
        'deal_path_engagement','critical_deal_flag'
    ]) }}                                                                                                                                     AS dim_crm_opportunity_deal_sk,
    {{ dbt_utils.generate_surrogate_key([
        'primary_campaign_source_id','generated_source','lead_source','net_new_source_categories','sales_qualified_source',
        'sales_qualified_source_grouped','sales_path','subscription_type','source_buckets',
        'opportunity_development_representative','sdr_or_bdr','iqm_submitted_by_role','sdr_pipeline_contribution'
    ]) }}                                                                                                                                     AS dim_crm_opportunity_source_and_path_sk,
    {{ dbt_utils.generate_surrogate_key([
        'dr_partner_deal_type','dr_partner_engagement','aggregate_partner','resale_partner_name',
        'partner_initiated_opportunity','calculated_partner_track'
    ]) }}                                                                                                                                     AS dim_crm_opportunity_partner_sk,

    {{ dbt_utils.generate_surrogate_key([
        'is_live', 'is_won', 'valid_deal_count', 'is_closed', 'is_edu_oss', 'is_ps_opp', 'is_public_sector_opp',
        'is_sao', 'is_win_rate_calc', 'is_net_arr_pipeline_created', 'is_net_arr_closed_deal',
        'is_new_logo_first_order', 'is_closed_won', 'is_web_portal_purchase', 'is_registration_from_portal',
        'is_stage_1_plus', 'is_stage_3_plus', 'is_stage_4_plus', 'is_lost', 'is_open', 'prep_crm_opportunity.is_active', 'is_risky',
        'is_credit', 'is_renewal', 'is_refund', 'prep_crm_opportunity.is_deleted', 'is_duplicate', 'is_excluded_from_pipeline_created',
        'is_contract_reset', 'fpa_master_bookings_flag', 'is_comp_new_logo_override', 'is_eligible_open_pipeline',
        'is_eligible_asp_analysis', 'is_eligible_age_analysis', 'is_eligible_churn_contraction',
        'is_booked_net_arr', 'is_downgrade', 'critical_deal_flag', 'is_abm_tier_sao', 'is_abm_tier_closed_won',
        'competitors_other_flag', 'competitors_gitlab_core_flag', 'competitors_none_flag',
        'competitors_github_enterprise_flag', 'competitors_bitbucket_server_flag', 'competitors_unknown_flag',
        'competitors_github_flag', 'competitors_gitlab_flag', 'competitors_jenkins_flag',
        'competitors_azure_devops_flag', 'competitors_svn_flag', 'competitors_bitbucket_flag',
        'competitors_atlassian_flag', 'competitors_perforce_flag', 'competitors_visual_studio_flag',
        'competitors_azure_flag', 'competitors_amazon_code_commit_flag', 'competitors_circleci_flag',
        'competitors_bamboo_flag', 'competitors_aws_flag'
    ]) }}                                                                                                                                     AS dim_crm_opportunity_flags_sk,

    {{ dbt_utils.generate_surrogate_key([
        'deal_path', 'opportunity_deal_size', 'deal_category',
        'deal_group', 'deal_size', 'calculated_deal_size', 'deal_path_engagement'
    ])  }}                                                                                                                                    AS dim_crm_opportunity_deal_sk,

    {{ dbt_utils.generate_surrogate_key([
        'primary_campaign_source_id', 'generated_source', 'lead_source', 'net_new_source_categories',
        'prep_crm_opportunity.sales_qualified_source', 'prep_crm_opportunity.sales_qualified_source_grouped', 
        'sales_path', 'subscription_type', 'source_buckets', 
        'opportunity_development_representative', 'sdr_or_bdr', 'iqm_submitted_by_role', 
        'sdr_pipeline_contribution'
    ]) }}                                                                                                                                     AS dim_crm_opportunity_source_and_path_sk,

    {{ dbt_utils.generate_surrogate_key([
        'dr_partner_deal_type', 'dr_partner_engagement', 'dr_primary_registration', 'dr_status',
        'dr_deal_id', 'aggregate_partner', 'partner_initiated_opportunity', 'calculated_partner_track', 
        'partner_account', 'partner_discount', 'partner_discount_calc', 'partner_margin_percentage', 
        'prep_crm_opportunity.partner_track', 'platform_partner', 'resale_partner_track', 'resale_partner_name', 'fulfillment_partner', 
        'fulfillment_partner_account_name', 'fulfillment_partner_partner_track', 'partner_account_account_name', 
        'partner_account_partner_track', 'influence_partner', 'comp_channel_neutral', 'distributor'
    ]) }}                                                                                                                                     AS dim_crm_opportunity_partner_sk,                                                                                                        

    {{ get_keyed_nulls('dim_sales_qualified_source.dim_sales_qualified_source_id') }}                                                         AS dim_sales_qualified_source_id,
    {{ get_keyed_nulls('dim_order_type.dim_order_type_id') }}                                                                                 AS dim_order_type_id,
    {{ get_keyed_nulls('dim_order_type_current.dim_order_type_id') }}                                                                         AS dim_order_type_current_id,
    {{ get_keyed_nulls('dim_dr_partner_engagement.dim_dr_partner_engagement_id') }}                                                           AS dim_dr_partner_engagement_id,
    {{ get_keyed_nulls('dim_alliance_type.dim_alliance_type_id') }}                                                                           AS dim_alliance_type_id,
    {{ get_keyed_nulls('dim_alliance_type_current.dim_alliance_type_id') }}                                                                   AS dim_alliance_type_current_id,
    {{ get_keyed_nulls('dim_channel_type.dim_channel_type_id') }}                                                                             AS dim_channel_type_id,
    
    -- Opportunity Owner Hierarchy
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_business_unit_id') }}                                                             AS dim_crm_opp_owner_business_unit_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_sales_segment_id') }}                                                             AS dim_crm_opp_owner_sales_segment_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_geo_id') }}                                                                       AS dim_crm_opp_owner_geo_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_region_id') }}                                                                    AS dim_crm_opp_owner_region_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_area_id') }}                                                                      AS dim_crm_opp_owner_area_stamped_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_name_id') }}                                                                 AS dim_crm_opp_owner_role_name_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_1_id') }}                                                              AS dim_crm_opp_owner_role_level_1_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_2_id') }}                                                              AS dim_crm_opp_owner_role_level_2_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_3_id') }}                                                              AS dim_crm_opp_owner_role_level_3_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_4_id') }}                                                              AS dim_crm_opp_owner_role_level_4_id,
    {{ get_keyed_nulls('dim_crm_user_hierarchy.dim_crm_user_role_level_5_id') }}                                                              AS dim_crm_opp_owner_role_level_5_id,
    
    -- User Hierarchy
    {{ get_keyed_nulls('sales_rep.dim_crm_user_hierarchy_sk') }}                                                                              AS dim_crm_user_hierarchy_live_sk,
    {{ get_keyed_nulls('sales_rep.dim_crm_user_business_unit_id') }}                                                                          AS dim_crm_user_business_unit_id,
    {{ get_keyed_nulls('sales_rep.dim_crm_user_sales_segment_id') }}                                                                          AS dim_crm_user_sales_segment_id,
    {{ get_keyed_nulls('sales_rep.dim_crm_user_geo_id') }}                                                                                    AS dim_crm_user_geo_id,
    {{ get_keyed_nulls('sales_rep.dim_crm_user_region_id') }}                                                                                 AS dim_crm_user_region_id,
    {{ get_keyed_nulls('sales_rep.dim_crm_user_area_id') }}                                                                                   AS dim_crm_user_area_id,
    
    -- Account User Hierarchy
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_hierarchy_sk') }}                                                                      AS dim_crm_user_hierarchy_account_user_sk,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_business_unit_id') }}                                                                  AS dim_crm_account_user_business_unit_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_sales_segment_id') }}                                                                  AS dim_crm_account_user_sales_segment_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_geo_id') }}                                                                            AS dim_crm_account_user_geo_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_region_id') }}                                                                         AS dim_crm_account_user_region_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_area_id') }}                                                                           AS dim_crm_account_user_area_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_name_id') }}                                                                      AS dim_crm_account_user_role_name_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_1_id') }}                                                                   AS dim_crm_account_user_role_level_1_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_2_id') }}                                                                   AS dim_crm_account_user_role_level_2_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_3_id') }}                                                                   AS dim_crm_account_user_role_level_3_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_4_id') }}                                                                   AS dim_crm_account_user_role_level_4_id,
    {{ get_keyed_nulls('sales_rep_account.dim_crm_user_role_level_5_id') }}                                                                   AS dim_crm_account_user_role_level_5_id,

    -- Current Account Set hierarchy 
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_sales_segment_id, dim_crm_opp_owner_sales_segment_stamped_id)  AS dim_crm_current_account_set_sales_segment_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_geo_id, dim_crm_opp_owner_geo_stamped_id)                      AS dim_crm_current_account_set_geo_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_region_id, dim_crm_opp_owner_region_stamped_id)                AS dim_crm_current_account_set_region_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_area_id, dim_crm_opp_owner_area_stamped_id)                    AS dim_crm_current_account_set_area_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_business_unit_id, dim_crm_opp_owner_business_unit_stamped_id)  AS dim_crm_current_account_set_business_unit_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_role_name_id, dim_crm_opp_owner_role_name_id)                  AS dim_crm_current_account_set_role_name_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_role_level_1_id, dim_crm_opp_owner_role_level_1_id)            AS dim_crm_current_account_set_role_level_1_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_role_level_2_id, dim_crm_opp_owner_role_level_2_id)            AS dim_crm_current_account_set_role_level_2_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_role_level_3_id, dim_crm_opp_owner_role_level_3_id)            AS dim_crm_current_account_set_role_level_3_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_role_level_4_id, dim_crm_opp_owner_role_level_4_id)            AS dim_crm_current_account_set_role_level_4_id,
    IFF(close_fiscal_year < dim_date.current_fiscal_year, dim_crm_account_user_role_level_5_id, dim_crm_opp_owner_role_level_5_id)            AS dim_crm_current_account_set_role_level_5_id,
    
    -- Key Process Dates
    created_date_id,
    sales_accepted_date_id,
    sales_qualified_date_id,
    close_date_id,
    arr_created_date_id,
    last_activity_date_id,
    sales_last_activity_date_id,
    subscription_start_date_id,
    subscription_end_date_id,
    {{ get_date_id('subscription_renewal_date') }} AS subscription_renewal_date_id,
    {{ get_date_id('quote_start_date') }} AS quote_start_date_id,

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
    incremental_acv                           AS iacv,
    net_incremental_acv                       AS net_iacv,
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
    override_arr_basis_clari  

  FROM prep_crm_opportunity
  LEFT JOIN dim_crm_account
    ON prep_crm_opportunity.dim_crm_account_id = dim_crm_account.dim_crm_account_id
  LEFT JOIN dim_sales_qualified_source
    ON prep_crm_opportunity.sales_qualified_source = dim_sales_qualified_source.sales_qualified_source_name
  LEFT JOIN dim_order_type 
    ON prep_crm_opportunity.order_type = dim_order_type.order_type_name
  LEFT JOIN dim_order_type as dim_order_type_current
    ON prep_crm_opportunity.order_type_current = dim_order_type_current.order_type_name
  LEFT JOIN dim_dr_partner_engagement
    ON prep_crm_opportunity.dr_partner_engagement = dim_dr_partner_engagement.dr_partner_engagement_name
  LEFT JOIN dim_alliance_type
    ON prep_crm_opportunity.alliance_type = dim_alliance_type.alliance_type_name
  LEFT JOIN dim_alliance_type AS dim_alliance_type_current
    ON prep_crm_opportunity.alliance_type_current = dim_alliance_type_current.alliance_type_name
  LEFT JOIN dim_channel_type
    ON prep_crm_opportunity.channel_type = dim_channel_type.channel_type_name
  LEFT JOIN sales_rep
    ON prep_crm_opportunity.dim_crm_user_id = sales_rep.dim_crm_user_id
  LEFT JOIN sales_rep AS sales_rep_account
    ON dim_crm_account.dim_crm_user_id = sales_rep_account.dim_crm_user_id
  LEFT JOIN dim_crm_user_hierarchy
    ON prep_crm_opportunity.dim_crm_opp_owner_stamped_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  LEFT JOIN dim_date
    ON prep_crm_opportunity.close_date_id = dim_date.date_id 
)
SELECT *
FROM final
