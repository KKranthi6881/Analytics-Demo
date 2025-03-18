{{ simple_cte([
    ('dim_crm_account','dim_crm_account'),
    ('dim_sales_qualified_source','dim_sales_qualified_source'),
    ('dim_order_type','dim_order_type'),
    ('dim_dr_partner_engagement', 'dim_dr_partner_engagement'), 
    ('dim_alliance_type', 'dim_alliance_type_scd'),
    ('dim_channel_type', 'dim_channel_type'),
    ('dim_date', 'dim_date'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('sales_rep', 'dim_crm_user')
]) }}

, fct_crm_opportunity AS (

  SELECT *
  FROM {{ ref('fct_crm_opportunity', v=2) }}

)
  
, dim_crm_opportunity AS (

  SELECT *
  FROM {{ ref('dim_crm_opportunity', v=2) }}

)

, final AS (

    SELECT

      --primary key
      mart_crm_opportunity.dim_crm_opportunity_id,
      mart_crm_opportunity.dim_crm_current_account_set_hierarchy_sk,
      
      --surrogate keys
      dim_crm_account.dim_parent_crm_account_id,
      mart_crm_opportunity.dim_crm_user_id,
      mart_crm_opportunity.duplicate_opportunity_id,
      mart_crm_opportunity.contract_reset_opportunity_id,
      mart_crm_opportunity.merged_crm_opportunity_id,
      mart_crm_opportunity.record_type_id,
      mart_crm_opportunity.ssp_id,
      dim_crm_account.dim_crm_account_id,

      -- opportunity attributes
      mart_crm_opportunity.opportunity_name,
      mart_crm_opportunity.stage_name,
      mart_crm_opportunity.reason_for_loss,
      mart_crm_opportunity.reason_for_loss_details,
      mart_crm_opportunity.reason_for_loss_staged,
      mart_crm_opportunity.reason_for_loss_calc,
      mart_crm_opportunity.risk_type,
      mart_crm_opportunity.risk_reasons,
      mart_crm_opportunity.downgrade_reason,
      mart_crm_opportunity.downgrade_details,
      mart_crm_opportunity.subscription_type,
      mart_crm_opportunity.closed_buckets,
      mart_crm_opportunity.opportunity_category,
      mart_crm_opportunity.source_buckets,
      mart_crm_opportunity.crm_sales_dev_rep_id,
      mart_crm_opportunity.crm_business_dev_rep_id,
      mart_crm_opportunity.opportunity_development_representative,
      mart_crm_opportunity.sdr_or_bdr,
      mart_crm_opportunity.iqm_submitted_by_role,
      mart_crm_opportunity.sdr_pipeline_contribution,
      mart_crm_opportunity.fpa_master_bookings_flag,
      mart_crm_opportunity.sales_path,
      mart_crm_opportunity.professional_services_value,
      mart_crm_opportunity.primary_solution_architect,
      mart_crm_opportunity.product_details,
      mart_crm_opportunity.product_category,
      mart_crm_opportunity.products_purchased,
      mart_crm_opportunity.growth_type,
      mart_crm_opportunity.opportunity_deal_size,
      mart_crm_opportunity.primary_campaign_source_id,
      mart_crm_opportunity.ga_client_id,
      mart_crm_opportunity.vsa_readout,
      mart_crm_opportunity.vsa_start_date,
      mart_crm_opportunity.vsa_end_date,
      mart_crm_opportunity.vsa_url,
      mart_crm_opportunity.vsa_status,
      mart_crm_opportunity.deployment_preference,
      mart_crm_opportunity.net_new_source_categories,
      mart_crm_opportunity.invoice_number,
      mart_crm_opportunity.opportunity_term,
      mart_crm_opportunity.stage_name_3plus,
      mart_crm_opportunity.stage_name_4plus,
      mart_crm_opportunity.stage_category,
      mart_crm_opportunity.deal_category,
      mart_crm_opportunity.deal_group,
      mart_crm_opportunity.deal_size,
      mart_crm_opportunity.calculated_deal_size,
      mart_crm_opportunity.dr_partner_engagement,
      mart_crm_opportunity.deal_path_engagement,
      mart_crm_opportunity.forecast_category_name,
      mart_crm_opportunity.opportunity_owner,
      mart_crm_opportunity.opportunity_owner_manager,
      mart_crm_opportunity.opportunity_owner_department,
      mart_crm_opportunity.opportunity_owner_role,
      mart_crm_opportunity.opportunity_owner_title,
      mart_crm_opportunity.solutions_to_be_replaced,
      mart_crm_opportunity.opportunity_health,
      mart_crm_opportunity.tam_notes,
      mart_crm_opportunity.generated_source,
      mart_crm_opportunity.churn_contraction_type,
      mart_crm_opportunity.churn_contraction_net_arr_bucket,
      mart_crm_opportunity.dim_crm_user_id AS owner_id,
      mart_crm_opportunity.resale_partner_name,
      mart_crm_opportunity.deal_path_name,
      dim_order_type.order_type_name                                       AS order_type,
      dim_order_type.order_type_grouped,
      dim_order_type_current.order_type_name                                  AS order_type_current,
      mart_crm_opportunity.dr_partner_engagement_name,
      dim_alliance_type_current.alliance_type_name,
      dim_alliance_type_current.alliance_type_short_name,
      dim_channel_type.channel_type_name,
      dim_sales_qualified_source.sales_qualified_source_name,
      dim_sales_qualified_source.sales_qualified_source_grouped,
      dim_sales_qualified_source.sqs_bucket_engagement,
      mart_crm_opportunity.record_type_name,
      mart_crm_opportunity.next_steps,
      mart_crm_opportunity.auto_renewal_status,
      mart_crm_opportunity.qsr_notes,
      mart_crm_opportunity.qsr_status,
      mart_crm_opportunity.manager_confidence,
      mart_crm_opportunity.renewal_risk_category,
      mart_crm_opportunity.renewal_swing_arr,
      mart_crm_opportunity.renewal_manager, 
      mart_crm_opportunity.renewal_forecast_health,

       -- Account fields
      dim_crm_account.crm_account_name,
      dim_crm_account.parent_crm_account_name,
      dim_crm_account.parent_crm_account_sales_segment,
      dim_crm_account.parent_crm_account_territory,
      dim_crm_account.parent_crm_account_geo,
      dim_crm_account.parent_crm_account_region,
      dim_crm_account.parent_crm_account_area,
      dim_crm_account.parent_crm_account_max_family_employee,
      dim_crm_account.parent_crm_account_upa_country,
      dim_crm_account.parent_crm_account_upa_state,
      dim_crm_account.parent_crm_account_upa_city,
      dim_crm_account.parent_crm_account_upa_street,
      dim_crm_account.parent_crm_account_upa_postal_code,
      dim_crm_account.parent_crm_account_business_unit,
      dim_crm_account.parent_crm_account_role_type,
      dim_crm_account.crm_account_employee_count,
      dim_crm_account.crm_account_gtm_strategy,
      dim_crm_account.crm_account_focus_account,
      dim_crm_account.crm_account_zi_technologies,
      dim_crm_account.is_jihu_account,

      -- Flags
      mart_crm_opportunity.is_won,
      mart_crm_opportunity.valid_deal_count,
      mart_crm_opportunity.is_closed,
      mart_crm_opportunity.is_edu_oss,
      mart_crm_opportunity.is_ps_opp,
      mart_crm_opportunity.is_sao,
      mart_crm_opportunity.is_win_rate_calc,
      mart_crm_opportunity.is_net_arr_pipeline_created,
      mart_crm_opportunity.is_net_arr_closed_deal,
      mart_crm_opportunity.is_new_logo_first_order,
      mart_crm_opportunity.is_closed_won,
      mart_crm_opportunity.is_web_portal_purchase,
      mart_crm_opportunity.is_stage_1_plus,
      mart_crm_opportunity.is_stage_3_plus,
      mart_crm_opportunity.is_stage_4_plus,
      mart_crm_opportunity.is_lost,
      mart_crm_opportunity.is_open,
      mart_crm_opportunity.is_active,
      mart_crm_opportunity.is_risky,
      mart_crm_opportunity.is_credit,
      mart_crm_opportunity.is_renewal,
      mart_crm_opportunity.is_refund,
      mart_crm_opportunity.is_deleted,
      mart_crm_opportunity.is_duplicate,
      mart_crm_opportunity.is_excluded_from_pipeline_created,
      mart_crm_opportunity.is_contract_reset,
      mart_crm_opportunity.is_comp_new_logo_override,
      mart_crm_opportunity.is_eligible_open_pipeline,
      mart_crm_opportunity.is_eligible_asp_analysis,
      mart_crm_opportunity.is_eligible_age_analysis,
      mart_crm_opportunity.is_eligible_churn_contraction,
      mart_crm_opportunity.is_booked_net_arr,
      mart_crm_opportunity.is_downgrade,
      mart_crm_opportunity.critical_deal_flag,
      mart_crm_opportunity.is_abm_tier_sao,
      mart_crm_opportunity.is_abm_tier_closed_won,

      -- Hierarchy reporting fields
      report_hierarchy.crm_user_sales_segment                                                         AS report_segment,
      report_hierarchy.crm_user_geo                                                                   AS report_geo,
      report_hierarchy.crm_user_region                                                                AS report_region,
      report_hierarchy.crm_user_area                                                                  AS report_area,
      report_hierarchy.crm_user_business_unit                                                         AS report_business_unit,
      report_hierarchy.crm_user_role_name                                                             AS report_role_name,
      report_hierarchy.crm_user_role_level_1                                                          AS report_role_level_1,
      report_hierarchy.crm_user_role_level_2                                                          AS report_role_level_2,
      report_hierarchy.crm_user_role_level_3                                                          AS report_role_level_3,
      report_hierarchy.crm_user_role_level_4                                                          AS report_role_level_4,
      report_hierarchy.crm_user_role_level_5                                                          AS report_role_level_5,

      -- crm owner/sales rep live fields
      dim_crm_user_hierarchy_live.crm_user_sales_segment,
      dim_crm_user_hierarchy_live.crm_user_sales_segment_grouped,
      dim_crm_user_hierarchy_live.crm_user_geo,
      dim_crm_user_hierarchy_live.crm_user_region,
      dim_crm_user_hierarchy_live.crm_user_area,
      dim_crm_user_hierarchy_live.crm_user_business_unit,
      {{ sales_segment_region_grouped('dim_crm_user_hierarchy_live.crm_user_sales_segment',
        'dim_crm_user_hierarchy_live.crm_user_geo', 'dim_crm_user_hierarchy_live.crm_user_region') }}
                                                                           AS crm_user_sales_segment_region_grouped,
      dim_crm_user_hierarchy_live.crm_user_role_name,
      dim_crm_user_hierarchy_live.crm_user_role_level_1,
      dim_crm_user_hierarchy_live.crm_user_role_level_2,
      dim_crm_user_hierarchy_live.crm_user_role_level_3,
      dim_crm_user_hierarchy_live.crm_user_role_level_4,
      dim_crm_user_hierarchy_live.crm_user_role_level_5,

       -- crm account owner/sales rep live fields
      dim_crm_user_hierarchy_account_owner.crm_user_sales_segment                                                       AS crm_account_user_sales_segment,
      dim_crm_user_hierarchy_account_owner.crm_user_sales_segment_grouped                                               AS crm_account_user_sales_segment_grouped,
      dim_crm_user_hierarchy_account_owner.crm_user_geo                                                                 AS crm_account_user_geo,
      dim_crm_user_hierarchy_account_owner.crm_user_region                                                              AS crm_account_user_region,
      dim_crm_user_hierarchy_account_owner.crm_user_area                                                                AS crm_account_user_area,
      dim_crm_user_hierarchy_account_owner.crm_user_business_unit                                                       AS crm_account_user_business_unit,
      {{ sales_segment_region_grouped('dim_crm_user_hierarchy_account_owner.crm_user_sales_segment',
        'dim_crm_user_hierarchy_account_owner.crm_user_geo', 'dim_crm_user_hierarchy_account_owner.crm_user_region') }}
                                                                                                                        AS crm_account_user_sales_segment_region_grouped,
      dim_crm_user_hierarchy_account_owner.crm_user_role_name                                                           AS crm_account_user_role_name,
      dim_crm_user_hierarchy_account_owner.crm_user_role_level_1                                                        AS crm_account_user_role_level_1,
      dim_crm_user_hierarchy_account_owner.crm_user_role_level_2                                                        AS crm_account_user_role_level_2,
      dim_crm_user_hierarchy_account_owner.crm_user_role_level_3                                                        AS crm_account_user_role_level_3,
      dim_crm_user_hierarchy_account_owner.crm_user_role_level_4                                                        AS crm_account_user_role_level_4,
      dim_crm_user_hierarchy_account_owner.crm_user_role_level_5                                                        AS crm_account_user_role_level_5,

      -- crm opp owner/account owner fields stamped at SAO date
      -- If the opportunity's SAO date is in a prior fiscal year, use the sales hierarchy from the account owner, unless the current account owner is a hybrid user, in which case
      -- use the account's sales hierarchy (account demographics fields)
      -- If the opportunity's SAO date in this fiscal year or is set a future fiscal year, use the stamped hierarchy
       CASE
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_sales_segment
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(IFF(dim_crm_account.parent_crm_account_sales_segment = 'Unknown', 'SMB', dim_crm_account.parent_crm_account_sales_segment))
        ELSE dim_crm_opportunity.sao_crm_opp_owner_sales_segment_stamped
      END                                                                                 AS sao_crm_opp_owner_sales_segment_stamped,
      CASE
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_sales_segment_grouped
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_sales_segment_grouped)
        ELSE dim_crm_opportunity.sao_crm_opp_owner_sales_segment_stamped_grouped
      END                                                                                 AS sao_crm_opp_owner_sales_segment_stamped_grouped,
      CASE
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_geo
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_geo)
        ELSE dim_crm_opportunity.sao_crm_opp_owner_geo_stamped
      END                                                                                 AS sao_crm_opp_owner_geo_stamped,
      CASE
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_region
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_region)
        ELSE dim_crm_opportunity.sao_crm_opp_owner_region_stamped
      END                                                                                 AS sao_crm_opp_owner_region_stamped,
      CASE
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_area
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_area)
        ELSE dim_crm_opportunity.sao_crm_opp_owner_area_stamped
      END                                                                                 AS sao_crm_opp_owner_area_stamped,
      CASE
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_sales_segment_region_grouped
        WHEN dim_date_sao_date.fiscal_year < dim_date_sao_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_segment_region_stamped_grouped)
        ELSE dim_crm_opportunity.sao_crm_opp_owner_segment_region_stamped_grouped
      END                                                                                 AS sao_crm_opp_owner_segment_region_stamped_grouped,

      -- crm opp owner/account owner test stamped fields stamped at close date
      -- If the opportunity closed in a prior fiscal year, use the sales hierarchy from the account owner, unless the current account owner is a hybrid user, in which case
      -- use the account's sales hierarchy (account demographics fields)
      -- If the opportunity closed in this fiscal year or is set to close in a future fiscal year, use the stamped hierarchy
      dim_crm_opportunity.crm_opp_owner_stamped_name,
      dim_crm_opportunity.crm_account_owner_stamped_name,
      CASE
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_sales_segment
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(IFF(dim_crm_account.parent_crm_account_sales_segment = 'Unknown', 'SMB', dim_crm_account.parent_crm_account_sales_segment))
        ELSE dim_crm_user_hierarchy.crm_user_sales_segment
      END                                                                                 AS crm_opp_owner_sales_segment_stamped,
      CASE
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_sales_segment_grouped
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_sales_segment_grouped)
        ELSE dim_crm_user_hierarchy.crm_user_sales_segment_grouped
      END                                                                                 AS crm_opp_owner_sales_segment_stamped_grouped,
      CASE
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_geo
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_geo)
        ELSE dim_crm_user_hierarchy.crm_user_geo
      END                                                                                 AS crm_opp_owner_geo_stamped,
      CASE
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_region
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_region)
        ELSE dim_crm_user_hierarchy.crm_user_region
      END                                                                                 AS crm_opp_owner_region_stamped,
      CASE
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_area
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_area)
        ELSE dim_crm_user_hierarchy.crm_user_area
      END                                                                                 AS crm_opp_owner_area_stamped,
      CASE
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_business_unit
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_business_unit)
        ELSE dim_crm_user_hierarchy.crm_user_business_unit
      END                                                                                 AS crm_opp_owner_business_unit_stamped,
      CASE
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 0
          THEN crm_account_user_sales_segment_region_grouped
        WHEN dim_date_close_date.fiscal_year < dim_date_close_date.current_fiscal_year AND sales_rep_account.is_hybrid_user = 1
          THEN UPPER(dim_crm_account.parent_crm_account_segment_region_stamped_grouped)
        ELSE dim_crm_user_hierarchy.crm_user_sales_segment_region_grouped
      END                                                                                 AS crm_opp_owner_sales_segment_region_stamped_grouped,

      -- Pipeline Velocity Account and Opp Owner Fields and Key Reporting Fields
      dim_crm_opportunity.opportunity_owner_user_segment,
      LOWER(
        dim_crm_opportunity.crm_account_owner_sales_segment
      ) AS account_owner_user_segment,
      LOWER(
        dim_crm_opportunity.crm_account_owner_geo
      ) AS account_owner_user_geo,
      LOWER(
        dim_crm_opportunity.crm_account_owner_region
      ) AS account_owner_user_region,
      LOWER(
        dim_crm_opportunity.crm_account_owner_area
      ) AS account_owner_user_area,

      -- channel fields
      mart_crm_opportunity.lead_source,
      mart_crm_opportunity.dr_partner_deal_type,
      mart_crm_opportunity.partner_account,
      mart_crm_opportunity.partner_account_name,
      mart_crm_opportunity.partner_gitlab_program,
      mart_crm_opportunity.calculated_partner_track,
      mart_crm_opportunity.dr_status,
      mart_crm_opportunity.distributor,
      mart_crm_opportunity.dr_deal_id,
      mart_crm_opportunity.dr_primary_registration,
      mart_crm_opportunity.influence_partner,
      mart_crm_opportunity.fulfillment_partner,
      fulfillment_partner.crm_account_name AS fulfillment_partner_name,
      mart_crm_opportunity.platform_partner,
      mart_crm_opportunity.partner_track,
      mart_crm_opportunity.resale_partner_track,
      mart_crm_opportunity.is_public_sector_opp,
      mart_crm_opportunity.is_registration_from_portal,
      mart_crm_opportunity.calculated_discount,
      mart_crm_opportunity.partner_discount,
      mart_crm_opportunity.partner_discount_calc,
      mart_crm_opportunity.comp_channel_neutral,
      mart_crm_opportunity.aggregate_partner,
      mart_crm_opportunity.count_crm_attribution_touchpoints,
      mart_crm_opportunity.weighted_linear_iacv,
      mart_crm_opportunity.count_campaigns,

      -- solutions-architech fields
      mart_crm_opportunity.sa_tech_evaluation_close_status,
      mart_crm_opportunity.sa_tech_evaluation_end_date,
      mart_crm_opportunity.sa_tech_evaluation_start_date,

      -- command plan fields
      mart_crm_opportunity.cp_partner,
      mart_crm_opportunity.cp_paper_process,
      mart_crm_opportunity.cp_help,
      mart_crm_opportunity.cp_review_notes,
      mart_crm_opportunity.cp_champion,
      mart_crm_opportunity.cp_close_plan,
      mart_crm_opportunity.cp_decision_criteria,
      mart_crm_opportunity.cp_decision_process,
      mart_crm_opportunity.cp_economic_buyer,
      mart_crm_opportunity.cp_identify_pain,
      mart_crm_opportunity.cp_metrics,
      mart_crm_opportunity.cp_risks,
      mart_crm_opportunity.cp_value_driver,
      mart_crm_opportunity.cp_why_do_anything_at_all,
      mart_crm_opportunity.cp_why_gitlab,
      mart_crm_opportunity.cp_why_now,
      mart_crm_opportunity.cp_score,
      mart_crm_opportunity.cp_use_cases,

      -- competitor flags
      mart_crm_opportunity.competitors,
      mart_crm_opportunity.competitors_other_flag,
      mart_crm_opportunity.competitors_gitlab_core_flag,
      mart_crm_opportunity.competitors_none_flag,
      mart_crm_opportunity.competitors_github_enterprise_flag,
      mart_crm_opportunity.competitors_bitbucket_server_flag,
      mart_crm_opportunity.competitors_unknown_flag,
      mart_crm_opportunity.competitors_github_flag,
      mart_crm_opportunity.competitors_gitlab_flag,
      mart_crm_opportunity.competitors_jenkins_flag,
      mart_crm_opportunity.competitors_azure_devops_flag,
      mart_crm_opportunity.competitors_svn_flag,
      mart_crm_opportunity.competitors_bitbucket_flag,
      mart_crm_opportunity.competitors_atlassian_flag,
      mart_crm_opportunity.competitors_perforce_flag,
      mart_crm_opportunity.competitors_visual_studio_flag,
      mart_crm_opportunity.competitors_azure_flag,
      mart_crm_opportunity.competitors_amazon_code_commit_flag,
      mart_crm_opportunity.competitors_circleci_flag,
      mart_crm_opportunity.competitors_bamboo_flag,
      mart_crm_opportunity.competitors_aws_flag,

      -- dates
      mart_crm_opportunity.created_date,
      mart_crm_opportunity.created_month,
      mart_crm_opportunity.created_fiscal_quarter_date,
      mart_crm_opportunity.created_fiscal_quarter_name,
      mart_crm_opportunity.created_fiscal_year,
      mart_crm_opportunity.sales_accepted_date,
      mart_crm_opportunity.sales_accepted_month,
      mart_crm_opportunity.sales_accepted_fiscal_quarter_date,
      mart_crm_opportunity.sales_accepted_fiscal_quarter_name,
      mart_crm_opportunity.sales_accepted_fiscal_year,
      mart_crm_opportunity.close_date,
      mart_crm_opportunity.close_month,
      mart_crm_opportunity.close_fiscal_quarter_date,
      mart_crm_opportunity.close_fiscal_quarter_name,
      mart_crm_opportunity.close_fiscal_year,
      mart_crm_opportunity.stage_0_pending_acceptance_date,
      mart_crm_opportunity.stage_0_pending_acceptance_month,
      mart_crm_opportunity.stage_0_pending_acceptance_fiscal_quarter_date,
      mart_crm_opportunity.stage_0_pending_acceptance_fiscal_quarter_name,
      mart_crm_opportunity.stage_0_pending_acceptance_fiscal_year,
      mart_crm_opportunity.stage_1_discovery_date,
      mart_crm_opportunity.stage_1_discovery_month,
      mart_crm_opportunity.stage_1_discovery_fiscal_quarter_date,
      mart_crm_opportunity.stage_1_discovery_fiscal_quarter_name,
      mart_crm_opportunity.stage_1_discovery_fiscal_year,
      mart_crm_opportunity.stage_2_scoping_date,
      mart_crm_opportunity.stage_2_scoping_month,
      mart_crm_opportunity.stage_2_scoping_fiscal_quarter_date,
      mart_crm_opportunity.stage_2_scoping_fiscal_quarter_name,
      mart_crm_opportunity.stage_2_scoping_fiscal_year,
      mart_crm_opportunity.stage_3_technical_evaluation_date,
      mart_crm_opportunity.stage_3_technical_evaluation_month,
      mart_crm_opportunity.stage_3_technical_evaluation_fiscal_quarter_date,
      mart_crm_opportunity.stage_3_technical_evaluation_fiscal_quarter_name,
      mart_crm_opportunity.stage_3_technical_evaluation_fiscal_year,
      mart_crm_opportunity.stage_4_proposal_date,
      mart_crm_opportunity.stage_4_proposal_month,
      mart_crm_opportunity.stage_4_proposal_fiscal_quarter_date,
      mart_crm_opportunity.stage_4_proposal_fiscal_quarter_name,
      mart_crm_opportunity.stage_4_proposal_fiscal_year,
      mart_crm_opportunity.stage_5_negotiating_date,
      mart_crm_opportunity.stage_5_negotiating_month,
      mart_crm_opportunity.stage_5_negotiating_fiscal_quarter_date,
      mart_crm_opportunity.stage_5_negotiating_fiscal_quarter_name,
      mart_crm_opportunity.stage_5_negotiating_fiscal_year,
      mart_crm_opportunity.stage_6_awaiting_signature_date_date,
      mart_crm_opportunity.stage_6_awaiting_signature_date_month,
      mart_crm_opportunity.stage_6_awaiting_signature_date_fiscal_quarter_date,
      mart_crm_opportunity.stage_6_awaiting_signature_date_fiscal_quarter_name,
      mart_crm_opportunity.stage_6_awaiting_signature_date_fiscal_year,
      mart_crm_opportunity.stage_6_closed_won_date,
      mart_crm_opportunity.stage_6_closed_won_month,
      mart_crm_opportunity.stage_6_closed_won_fiscal_quarter_date,
      mart_crm_opportunity.stage_6_closed_won_fiscal_quarter_name,
      mart_crm_opportunity.stage_6_closed_won_fiscal_year,
      mart_crm_opportunity.stage_6_closed_lost_date,
      mart_crm_opportunity.stage_6_closed_lost_month,
      mart_crm_opportunity.stage_6_closed_lost_fiscal_quarter_date,
      mart_crm_opportunity.stage_6_closed_lost_fiscal_quarter_name,
      mart_crm_opportunity.stage_6_closed_lost_fiscal_year,
      mart_crm_opportunity.subscription_start_date,
      mart_crm_opportunity.subscription_start_month,
      mart_crm_opportunity.subscription_start_fiscal_quarter_date,
      mart_crm_opportunity.subscription_start_fiscal_quarter_name,
      mart_crm_opportunity.subscription_start_fiscal_year,
      mart_crm_opportunity.subscription_end_date,
      mart_crm_opportunity.subscription_end_month,
      mart_crm_opportunity.subscription_end_fiscal_quarter_date,
      mart_crm_opportunity.subscription_end_fiscal_quarter_name,
      mart_crm_opportunity.subscription_end_fiscal_year,
      mart_crm_opportunity.sales_qualified_date,
      mart_crm_opportunity.sales_qualified_month,
      mart_crm_opportunity.sales_qualified_fiscal_quarter_date,
      mart_crm_opportunity.sales_qualified_fiscal_quarter_name,
      mart_crm_opportunity.sales_qualified_fiscal_year,
      mart_crm_opportunity.last_activity_date,
      mart_crm_opportunity.last_activity_month,
      mart_crm_opportunity.last_activity_fiscal_quarter_date,
      mart_crm_opportunity.last_activity_fiscal_quarter_name,
      mart_crm_opportunity.last_activity_fiscal_year,
      mart_crm_opportunity.sales_last_activity_date,
      mart_crm_opportunity.sales_last_activity_month,
      mart_crm_opportunity.sales_last_activity_fiscal_quarter_date,
      mart_crm_opportunity.sales_last_activity_fiscal_quarter_name,
      mart_crm_opportunity.sales_last_activity_fiscal_year,
      mart_crm_opportunity.technical_evaluation_date,
      mart_crm_opportunity.technical_evaluation_month,
      mart_crm_opportunity.technical_evaluation_fiscal_quarter_date,
      mart_crm_opportunity.technical_evaluation_fiscal_quarter_name,
      mart_crm_opportunity.technical_evaluation_fiscal_year,
      mart_crm_opportunity.arr_created_date,
      mart_crm_opportunity.arr_created_month,
      mart_crm_opportunity.arr_created_fiscal_quarter_date,
      mart_crm_opportunity.arr_created_fiscal_quarter_name,
      mart_crm_opportunity.arr_created_fiscal_year,
      mart_crm_opportunity.pipeline_created_date,
      mart_crm_opportunity.pipeline_created_month,
      mart_crm_opportunity.pipeline_created_fiscal_quarter_date,
      mart_crm_opportunity.pipeline_created_fiscal_quarter_name,
      mart_crm_opportunity.pipeline_created_fiscal_year,
      mart_crm_opportunity.net_arr_created_date,
      mart_crm_opportunity.net_arr_created_month,
      mart_crm_opportunity.net_arr_created_fiscal_quarter_date,
      mart_crm_opportunity.net_arr_created_fiscal_quarter_name,
      mart_crm_opportunity.net_arr_created_fiscal_year,
      mart_crm_opportunity.days_in_0_pending_acceptance,
      mart_crm_opportunity.days_in_1_discovery,
      mart_crm_opportunity.days_in_2_scoping,
      mart_crm_opportunity.days_in_3_technical_evaluation,
      mart_crm_opportunity.days_in_4_proposal,
      mart_crm_opportunity.days_in_5_negotiating,
      mart_crm_opportunity.days_in_sao,
      mart_crm_opportunity.calculated_age_in_days,
      mart_crm_opportunity.days_since_last_activity,

      --additive fields
      mart_crm_opportunity.arr_basis,
      mart_crm_opportunity.iacv,
      mart_crm_opportunity.net_iacv,
      mart_crm_opportunity.opportunity_based_iacv_to_net_arr_ratio,
      mart_crm_opportunity.segment_order_type_iacv_to_net_arr_ratio,
      mart_crm_opportunity.calculated_from_ratio_net_arr,
      mart_crm_opportunity.net_arr,
      mart_crm_opportunity.net_arr_stage_1,
      mart_crm_opportunity.xdr_net_arr_stage_1,
      mart_crm_opportunity.xdr_net_arr_stage_3,
      mart_crm_opportunity.enterprise_agile_planning_net_arr,
      mart_crm_opportunity.duo_net_arr,
      mart_crm_opportunity.raw_net_arr,
      mart_crm_opportunity.created_and_won_same_quarter_net_arr,
      mart_crm_opportunity.new_logo_count,
      mart_crm_opportunity.amount,
      mart_crm_opportunity.open_1plus_deal_count,
      mart_crm_opportunity.open_3plus_deal_count,
      mart_crm_opportunity.open_4plus_deal_count,
      mart_crm_opportunity.booked_deal_count,
      mart_crm_opportunity.churned_contraction_deal_count,
      mart_crm_opportunity.open_1plus_net_arr,
      mart_crm_opportunity.open_3plus_net_arr,
      mart_crm_opportunity.open_4plus_net_arr,
      mart_crm_opportunity.booked_net_arr,
      mart_crm_opportunity.churned_contraction_net_arr,
      mart_crm_opportunity.calculated_deal_count,
      mart_crm_opportunity.booked_churned_contraction_deal_count,
      mart_crm_opportunity.booked_churned_contraction_net_arr,
      mart_crm_opportunity.arr,
      mart_crm_opportunity.recurring_amount,
      mart_crm_opportunity.true_up_amount,
      mart_crm_opportunity.proserv_amount,
      mart_crm_opportunity.other_non_recurring_amount,
      mart_crm_opportunity.renewal_amount,
      mart_crm_opportunity.total_contract_value,
      mart_crm_opportunity.days_in_stage,
      mart_crm_opportunity.vsa_start_date_net_arr,
      mart_crm_opportunity.won_arr_basis_for_clari,
      mart_crm_opportunity.arr_basis_for_clari,
      mart_crm_opportunity.forecasted_churn_for_clari,
      mart_crm_opportunity.override_arr_basis_clari,
      mart_crm_opportunity.cycle_time_in_days,
      mart_crm_opportunity.created_arr,
      mart_crm_opportunity.closed_won_opps,
      mart_crm_opportunity.closed_opps,
      mart_crm_opportunity.created_deals,
      mart_crm_opportunity.positive_booked_deal_count,
      mart_crm_opportunity.positive_booked_net_arr,
      mart_crm_opportunity.positive_open_deal_count,
      mart_crm_opportunity.positive_open_net_arr,
      mart_crm_opportunity.closed_deals,
      mart_crm_opportunity.closed_net_arr

    FROM mart_crm_opportunity
    LEFT JOIN dim_crm_opportunity 
      ON mart_crm_opportunity.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
    LEFT JOIN fct_crm_opportunity
      ON mart_crm_opportunity.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
    LEFT JOIN dim_crm_account
      ON mart_crm_opportunity.dim_crm_account_id = dim_crm_account.dim_crm_account_id
    LEFT JOIN dim_sales_qualified_source
      ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
    LEFT JOIN dim_order_type
      ON fct_crm_opportunity.dim_order_type_id = dim_order_type.dim_order_type_id
    LEFT JOIN dim_order_type AS dim_order_type_current 
      ON fct_crm_opportunity.dim_order_type_current_id = dim_order_type_current.dim_order_type_id
    LEFT JOIN dim_alliance_type AS dim_alliance_type_current
      ON fct_crm_opportunity.dim_alliance_type_current_id = dim_alliance_type_current.dim_alliance_type_id
    LEFT JOIN dim_channel_type
      ON fct_crm_opportunity.dim_channel_type_id = dim_channel_type.dim_channel_type_id
    LEFT JOIN dim_date AS dim_date_close_date
      ON mart_crm_opportunity.close_date = dim_date_close_date.date_day
    LEFT JOIN dim_crm_user_hierarchy AS report_hierarchy
      ON mart_crm_opportunity.dim_crm_current_account_set_hierarchy_sk = report_hierarchy.dim_crm_user_hierarchy_sk
    LEFT JOIN dim_crm_user_hierarchy
      ON fct_crm_opportunity.dim_crm_opp_owner_stamped_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk
    LEFT JOIN dim_crm_user_hierarchy AS dim_crm_user_hierarchy_live
      ON fct_crm_opportunity.dim_crm_user_hierarchy_live_sk = dim_crm_user_hierarchy_live.dim_crm_user_hierarchy_sk
    LEFT JOIN dim_crm_user_hierarchy AS dim_crm_user_hierarchy_account_owner
      ON fct_crm_opportunity.dim_crm_user_hierarchy_account_user_sk = dim_crm_user_hierarchy_account_owner.dim_crm_user_hierarchy_sk
    LEFT JOIN dim_date AS dim_date_sao_date
      ON mart_crm_opportunity.sales_accepted_date = dim_date_sao_date.date_day
    LEFT JOIN dim_date close_date
      ON fct_crm_opportunity.close_date_id = close_date.date_id
    LEFT JOIN dim_crm_account AS partner_account
      ON mart_crm_opportunity.partner_account = partner_account.dim_crm_account_id 
    LEFT JOIN dim_crm_account AS fulfillment_partner
      ON mart_crm_opportunity.fulfillment_partner = fulfillment_partner.dim_crm_account_id
    LEFT JOIN sales_rep AS sales_rep_account
      ON dim_crm_account.dim_crm_user_id = sales_rep_account.dim_crm_user_id

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@jeanpeguero",
    updated_by="@dnel",
    created_date="2022-02-28",
    updated_date="2025-03-18"
  ) }}
