{{ config(
    tags=["mnpi", "six_hourly"]
) }}

WITH source AS (

  SELECT *
  FROM {{ ref('sfdc_opportunity_snapshots_source', v='2') }}

),

calculations AS (
  SELECT
    -- Identifiers and Keys
    source.opportunity_id                                                                 AS dim_crm_opportunity_id,
    {{ get_keyed_nulls('source.owner_id') }}                                              AS dim_crm_user_id,
    source.merged_opportunity_id                                                          AS merged_crm_opportunity_id,
    source.contract_reset_opportunity_id,
    source.duplicate_opportunity_id,
    source.dr_deal_id,
    source.ssp_id,    
    source.account_id                                                                     AS dim_crm_account_id,
    source.parent_opportunity_id                                                          AS dim_parent_crm_opportunity_id,

    -- Date ID Fields
    {{ get_date_id('source.created_date') }}                                              AS created_date_id,
    {{ get_date_id('source.sales_accepted_date') }}                                       AS sales_accepted_date_id,
    {{ get_date_id('source.close_date') }}                                                AS close_date_id,
    {{ get_date_id('source.stage_0_pending_acceptance_date') }}                           AS stage_0_pending_acceptance_date_id,
    {{ get_date_id('source.stage_1_discovery_date') }}                                    AS stage_1_discovery_date_id,
    {{ get_date_id('source.stage_2_scoping_date') }}                                      AS stage_2_scoping_date_id,
    {{ get_date_id('source.stage_3_technical_evaluation_date') }}                         AS stage_3_technical_evaluation_date_id,
    {{ get_date_id('source.stage_4_proposal_date') }}                                     AS stage_4_proposal_date_id,
    {{ get_date_id('source.stage_5_negotiating_date') }}                                  AS stage_5_negotiating_date_id,
    {{ get_date_id('source.stage_6_awaiting_signature_date') }}                           AS stage_6_awaiting_signature_date_id,
    {{ get_date_id('source.stage_6_closed_won_date') }}                                   AS stage_6_closed_won_date_id,
    {{ get_date_id('source.stage_6_closed_lost_date') }}                                  AS stage_6_closed_lost_date_id,
    {{ get_date_id('source.technical_evaluation_date') }}                                 AS technical_evaluation_date_id,
    {{ get_date_id('source.last_activity_date') }}                                        AS last_activity_date_id,
    {{ get_date_id('source.sales_last_activity_date') }}                                  AS sales_last_activity_date_id,
    {{ get_date_id('source.subscription_start_date') }}                                   AS subscription_start_date_id,
    {{ get_date_id('source.subscription_end_date') }}                                     AS subscription_end_date_id,
    {{ get_date_id('source.sales_qualified_date') }}                                      AS sales_qualified_date_id,

    -- Timestamp and Dates
    DATEDIFF(DAYS, last_activity_date::DATE, CURRENT_DATE)                                AS days_since_last_activity,
    source.created_date::DATE                                                             AS created_date,
    source.sales_accepted_date::DATE                                                      AS sales_accepted_date,
    source.close_date::DATE                                                               AS close_date,
    CASE
      WHEN stage_name = '0-Pending Acceptance' THEN stage_0_pending_acceptance_date
      WHEN stage_name = '1-Discovery' THEN stage_1_discovery_date
      WHEN stage_name = '2-Scoping' THEN stage_2_scoping_date
      WHEN stage_name = '3-Technical Evaluation' THEN stage_3_technical_evaluation_date
      WHEN stage_name = '4-Proposal' THEN stage_4_proposal_date
      WHEN stage_name = '5-Negotiating' THEN stage_5_negotiating_date
      WHEN stage_name = '6-Awaiting Signature' THEN stage_6_awaiting_signature_date
    END                                                                                   AS calculation_days_in_stage_date,
    DATEDIFF(DAYS, calculation_days_in_stage_date::DATE, CURRENT_DATE::DATE) + 1          AS days_in_stage,
    CASE
      WHEN DATE_PART('month', source.close_date) < 2
        THEN DATE_PART('year', source.close_date)
      ELSE (DATE_PART('year', source.close_date) + 1)
    END                                                                                   AS close_fiscal_year,
    {{ get_date_id('source.iacv_created_date') }}                                         AS arr_created_date_id,
    source.iacv_created_date                                                              AS arr_created_date,

    -- Opportunity Details
    source.opportunity_development_representative,
    source.opportunity_health,
    source.opportunity_name,
    source.opportunity_owner,
    source.opportunity_owner_department,
    source.opportunity_owner_manager,
    source.order_type_current,
    source.order_type_stamped                                                             AS order_type,
    source.opportunity_term                                                               AS opportunity_term_base,
    {{ sfdc_source_buckets('lead_source') }}
    {{ deal_path_cleaning('deal_path') }}                                                 AS deal_path,
    {{ sales_qualified_source_cleaning('generated_source') }}                             AS sales_qualified_source,
    {{ sales_qualified_source_grouped('sales_qualified_source') }} 
                                                                                          AS sales_qualified_source_grouped,
    {{ sqs_bucket_engagement('sales_qualified_source') }}                                 AS sqs_bucket_engagement,
    source.account_owner,
    source.crm_account_owner_stamped_name,
    source.crm_opp_owner_stamped_name,
    source.crm_opp_owner_user_role_type_stamped,
    source.opportunity_category,
    source.opportunity_name,
    source.opportunity_owner,
    source.opportunity_owner_department,
    source.opportunity_owner_manager,
    source.vsa_status,

    -- Deal Metrics and Growth
    {{ sfdc_deal_size('net_arr', 'deal_size') }},
    CASE
      WHEN order_type_stamped = '1. New - First Order'
        THEN 'New - First Order'
      WHEN order_type_stamped IN ('2. New - Connected', '3. Growth', '4. Contraction', '5. Churn - Partial', '6. Churn - Final')
        THEN 'Growth / Connected / Churn / Contraction'
      WHEN order_type_stamped IN ('7. PS / Other')
        THEN 'Consumption / PS / Other'
      ELSE 'Missing order_type_name_grouped'
    END                                                                                   AS order_type_grouped,
    {{ growth_type('order_type_stamped', 'arr_basis') }}                                  AS growth_type,

    -- Hierarchy
    {{ sales_hierarchy_sales_segment_cleaning('user_segment') }}                          AS crm_opp_owner_sales_segment_stamped,
    CASE
      WHEN crm_opp_owner_sales_segment_stamped IN ('Large', 'PubSec') THEN 'Large'
      ELSE crm_opp_owner_sales_segment_stamped
    END                                                                                   AS user_segment_stamped_grouped,
    CONCAT(
      crm_opp_owner_sales_segment_stamped,
      '-',
      user_geo_stamped,
      '-',
      user_region_stamped,
      '-',
      user_area_stamped
    )                                                                                     AS crm_opp_owner_sales_segment_geo_region_area_stamped,
    CASE
      WHEN sao_crm_opp_owner_sales_segment_stamped IN ('Large', 'PubSec') THEN 'Large'
      ELSE sao_crm_opp_owner_sales_segment_stamped
    END                                                                                   AS sao_crm_opp_owner_sales_segment_stamped_grouped,
    {{ sales_segment_region_grouped('sao_crm_opp_owner_sales_segment_stamped', 'sao_crm_opp_owner_geo_stamped', 'sao_crm_opp_owner_region_stamped') }} 
                                                                                          AS sao_crm_opp_owner_segment_region_stamped_grouped,
    source.user_geo_stamped                                                               AS crm_opp_owner_geo_stamped,
    source.user_region_stamped                                                            AS crm_opp_owner_region_stamped,
    source.user_area_stamped                                                              AS crm_opp_owner_area_stamped,
    source.user_business_unit_stamped                                                     AS crm_opp_owner_business_unit_stamped,
    CASE
      WHEN is_web_portal_purchase THEN 'Web Direct'
      WHEN net_arr < 5000 THEN '<5K'
      WHEN net_arr < 25000 THEN '5-25K'
      WHEN net_arr < 100000 THEN '25-100K'
      WHEN net_arr < 250000 THEN '100-250K'
      WHEN net_arr > 250000 THEN '250K+'
      ELSE 'Missing opportunity_deal_size'
    END                                                                                   AS opportunity_deal_size,
    COALESCE({{ sales_segment_cleaning('sales_segmentation_employees') }}, 'Unknown') 
            AS sales_segment,
    {{ sales_segment_cleaning('ultimate_parent_sales_segment_emp') }}                     AS parent_segment,
    COALESCE({{ sales_segment_cleaning('sales_segmentation_employees') }}, 'Unknown') 
            AS division_sales_segment_stamped,
    {{ channel_type('sqs_bucket_engagement', 'order_type_stamped') }}                     AS channel_type,

    COALESCE((
      days_in_stage > 30
      OR source.incremental_acv > 100000
      OR source.pushed_count > 0
    ), FALSE)                                                                             AS is_risky,
    IFF(source.stage_name IN (
      '1-Discovery', '2-Developing', '2-Scoping', 
      '3-Technical Evaluation', '4-Proposal', 'Closed Won', 
      '5-Negotiating', '6-Awaiting Signature', '7-Closing'
    ), 1, 0)                                                                              AS is_stage_1_plus,
    IFF(source.stage_name IN (
      '3-Technical Evaluation', '4-Proposal', 'Closed Won', 
      '5-Negotiating', '6-Awaiting Signature', '7-Closing'
    ), 1, 0)                                                                              AS is_stage_3_plus,
    IFF(source.stage_name IN (
      '4-Proposal', 'Closed Won', '5-Negotiating', 
      '6-Awaiting Signature', '7-Closing'
    ), 1, 0)                                                                              AS is_stage_4_plus,
    IFF(source.stage_name IN ('8-Closed Lost', 'Closed Lost'), 1, 0)                      AS is_lost,
    IFF(LOWER(source.sales_type) LIKE '%renewal%', 1, 0)                                  AS is_renewal,
    CASE
      WHEN source.stage_name IN ('10-Duplicate') THEN 1
      ELSE 0
    END                                                                                   AS is_duplicate,
    source.is_closedis_closed,
    source.is_deletedis_deleted,
    source.is_downgradeis_downgrade,
    source.is_edu_ossis_edu_oss,
    source.is_focus_partner,
    source.is_ps_oppis_ps_opp,
    source.is_public_sector_oppis_public_sector_opp,
    source.is_refund,
    source.is_registration_from_portal,
    source.is_swing_deal,
    source.is_web_portal_purchase,
    IFF(source.comp_new_logo_override = 'Yes', 1, 0)                                      AS is_comp_new_logo_override,
    IFF(acv >= 0, 1, 0)                                                                   AS is_closed_deals,
    source.is_pipeline_created_eligible,
    CASE
      WHEN source.days_in_sao < 0 THEN '1. Closed in < 0 days'
      WHEN source.days_in_sao BETWEEN 0 AND 30 THEN '2. Closed in 0-30 days'
      WHEN source.days_in_sao BETWEEN 31 AND 60 THEN '3. Closed in 31-60 days'
      WHEN source.days_in_sao BETWEEN 61 AND 90 THEN '4. Closed in 61-90 days'
      WHEN source.days_in_sao BETWEEN 91 AND 180 THEN '5. Closed in 91-180 days'
      WHEN source.days_in_sao BETWEEN 181 AND 270 THEN '6. Closed in 181-270 days'
      WHEN source.days_in_sao > 270 THEN '7. Closed in > 270 days'
    END                                                                                   AS closed_buckets,
    CASE
      WHEN source.created_date < '2022-02-01' THEN 'Legacy'
      WHEN source.crm_sales_dev_rep_id IS NOT NULL 
           AND source.crm_business_dev_rep_id IS NOT NULL THEN 'SDR & BDR'
      WHEN source.crm_sales_dev_rep_id IS NOT NULL THEN 'SDR'
      WHEN source.crm_business_dev_rep_id IS NOT NULL THEN 'BDR'
      ELSE 'No XDR Assigned'
    END                                                                                   AS sdr_or_bdr,
    COALESCE(source.reason_for_loss, source.downgrade_reason)                             AS reason_for_loss_staged,
    CASE
      WHEN reason_for_loss_staged IN (
        'Do Nothing', 'Other', 'Competitive Loss', 'Operational Silos'
      ) OR reason_for_loss_staged IS NULL THEN 'Unknown'
      WHEN reason_for_loss_staged IN (
        'Missing Feature', 'Product value/gaps', 
        'Stayed with Community Edition', 'Budget/Value Unperceived'
      ) THEN 'Product Value / Gaps'
      WHEN reason_for_loss_staged IN (
        'Lack of Engagement / Sponsor', 'Went Silent', 'Evangelist Left'
      ) THEN 'Lack of Engagement / Sponsor'
      WHEN reason_for_loss_staged IN ('Loss of Budget', 'No budget') THEN 'Loss of Budget'
      WHEN reason_for_loss_staged = 'Merged into another opportunity' THEN 'Merged Opp'
      WHEN reason_for_loss_staged = 'Stale Opportunity' THEN 'No Progression - Auto-close'
      WHEN reason_for_loss_staged IN ('Product Quality / Availability') THEN 'Product Quality / Availability'
      ELSE reason_for_loss_staged
    END                                                                                   AS reason_for_loss_calc,

    -- Stage Name Calculations
    CASE
      WHEN source.stage_name IN (
        '00-Pre Opportunity', '0-Pending Acceptance', '0-Qualifying',
        'Developing', '1-Discovery', '2-Developing', '2-Scoping'
      )
        THEN 'Pipeline'
      WHEN source.stage_name IN (
        '3-Technical Evaluation', '4-Proposal', '5-Negotiating',
        '6-Awaiting Signature', '7-Closing'
      )
        THEN '3+ Pipeline'
      WHEN source.stage_name IN ('8-Closed Lost', 'Closed Lost')
        THEN 'Lost'
      WHEN source.stage_name IN ('Closed Won')
        THEN 'Closed Won'
      ELSE 'Other'
    END                                                                                   AS stage_name_3plus,

    CASE
      WHEN source.stage_name IN (
        '00-Pre Opportunity', '0-Pending Acceptance', '0-Qualifying',
        'Developing', '1-Discovery', '2-Developing', '2-Scoping',
        '3-Technical Evaluation'
      )
        THEN 'Pipeline'
      WHEN source.stage_name IN (
        '4-Proposal', '5-Negotiating', '6-Awaiting Signature', '7-Closing'
      )
        THEN '4+ Pipeline'
      WHEN source.stage_name IN ('8-Closed Lost', 'Closed Lost')
        THEN 'Lost'
      WHEN source.stage_name IN ('Closed Won')
        THEN 'Closed Won'
      ELSE 'Other'
    END                                                                                   AS stage_name_4plus,

    -- Competitors
    IFF(CONTAINS(source.competitors, 'Other'), 1, 0)                                      AS competitors_other_flag,
    IFF(CONTAINS(source.competitors, 'GitLab Core'), 1, 0)                                AS competitors_gitlab_core_flag,
    IFF(CONTAINS(source.competitors, 'None'), 1, 0)                                       AS competitors_none_flag,
    IFF(CONTAINS(source.competitors, 'GitHub Enterprise'), 1, 0)                          AS competitors_github_enterprise_flag,
    IFF(CONTAINS(source.competitors, 'BitBucket Server'), 1, 0)                           AS competitors_bitbucket_server_flag,
    IFF(CONTAINS(source.competitors, 'Unknown'), 1, 0)                                    AS competitors_unknown_flag,
    IFF(CONTAINS(source.competitors, 'GitHub.com'), 1, 0)                                 AS competitors_github_flag,
    IFF(CONTAINS(source.competitors, 'GitLab.com'), 1, 0)                                 AS competitors_gitlab_flag,
    IFF(CONTAINS(source.competitors, 'Jenkins'), 1, 0)                                    AS competitors_jenkins_flag,
    IFF(CONTAINS(source.competitors, 'Azure DevOps'), 1, 0)                               AS competitors_azure_devops_flag,
    IFF(CONTAINS(source.competitors, 'SVN'), 1, 0)                                        AS competitors_svn_flag,
    IFF(CONTAINS(source.competitors, 'BitBucket.Org'), 1, 0)                              AS competitors_bitbucket_flag,
    IFF(CONTAINS(source.competitors, 'Atlassian'), 1, 0)                                  AS competitors_atlassian_flag,
    IFF(CONTAINS(source.competitors, 'Perforce'), 1, 0)                                   AS competitors_perforce_flag,
    IFF(CONTAINS(source.competitors, 'Visual Studio Team Services'), 1, 0) 
                                                                                          AS competitors_visual_studio_flag,
    IFF(CONTAINS(source.competitors, 'Azure'), 1, 0)                                      AS competitors_azure_flag,
    IFF(CONTAINS(source.competitors, 'Amazon Code Commit'), 1, 0)                         AS competitors_amazon_code_commit_flag,
    IFF(CONTAINS(source.competitors, 'CircleCI'), 1, 0)                                   AS competitors_circleci_flag,
    IFF(CONTAINS(source.competitors, 'Bamboo'), 1, 0)                                     AS competitors_bamboo_flag,
    IFF(CONTAINS(source.competitors, 'AWS'), 1, 0)                                        AS competitors_aws_flag,
    source.competitorscompetitors,
    source.comp_channel_neutralcomp_channel_neutral,
    source.comp_new_logo_override,

    -- Financial Metrics
    source.incremental_acv                                                                AS iacv,
    source.net_incremental_acv                                                            AS net_iacv,
    source.acv,
    source.arr,
    source.amount,
    source.arr_basis,
    source.arr_basis_for_clari,
    source.calculated_discount,
    source.downgrade_iacv,
    source.enterprise_agile_planning_net_arr,
    source.forecasted_iacv,
    source.refund_iacv,
    source.net_arr_stage_1,
    source.net_incremental_acv,
    source.renewal_acv,
    source.renewal_amount,
    source.true_up_amount,
    source.true_up_value,
    source.upside_swing_deal_iacv,
    source.other_non_recurring_amount,
    source.xdr_net_arr_stage_1,
    source.xdr_net_arr_stage_3,
    source.net_arr                                                                        AS raw_net_arr,

    -- Partner Details
    source.aggregate_partner                                                              AS aggregate_partner,
    source.partner_account                                                                AS partner_account,
    source.partner_discount                                                               AS partner_discount,
    source.partner_margin_percentage                                                      AS partner_margin_percentage,
    source.partner_track                                                                  AS partner_track,
    source.platform_partner                                                               AS platform_partner,
    source.fulfillment_partner                                                            AS fulfillment_partner,
    source.influence_partner                                                              AS influence_partner,
    source.partner_discount_calc                                                          AS partner_discount_calc,

    -- Sales Details
    source.sales_type                                                                     AS sales_type,
    source.generated_source                                                               AS generated_source,
    source.sales_path                                                                     AS sales_path,
    source.sales_qualified_date                                                           AS sales_qualified_date,

    -- Timestamps and Dates
    source.iacv_created_date                                                              AS iacv_created_date,
    source.days_in_0_pending_acceptance                                                   AS days_in_0_pending_acceptance,
    source.days_in_1_discovery                                                            AS days_in_1_discovery,
    source.days_in_2_scoping                                                              AS days_in_2_scoping,
    source.days_in_3_technical_evaluation                                                 AS days_in_3_technical_evaluation,
    source.days_in_4_proposal                                                             AS days_in_4_proposal,
    source.days_in_5_negotiating                                                          AS days_in_5_negotiating,
    source.days_in_sao                                                                    AS days_in_sao,
    source.subscription_end_date                                                          AS subscription_end_date,
    source.subscription_start_date                                                        AS subscription_start_date,
    source.stage_0_pending_acceptance_date                                                AS stage_0_pending_acceptance_date,
    source.stage_1_discovery_date                                                         AS stage_1_discovery_date,
    source.stage_2_scoping_date                                                           AS stage_2_scoping_date,
    source.stage_3_technical_evaluation_date                                              AS stage_3_technical_evaluation_date,
    source.stage_4_proposal_date                                                          AS stage_4_proposal_date,
    source.stage_5_negotiating_date                                                       AS stage_5_negotiating_date,
    source.stage_6_awaiting_signature_date                                                AS stage_6_awaiting_signature_date,
    source.stage_6_closed_lost_date                                                       AS stage_6_closed_lost_date,
    source.stage_6_closed_won_date                                                        AS stage_6_closed_won_date,

    -- CPQ Details
    source.cp_champion                                                                     AS cp_champion,
    source.cp_close_plan                                                                   AS cp_close_plan,
    source.cp_decision_criteria                                                            AS cp_decision_criteria,
    source.cp_decision_process                                                             AS cp_decision_process,
    source.cp_economic_buyer                                                               AS cp_economic_buyer,
    source.cp_help                                                                         AS cp_help,
    source.cp_identify_pain                                                                AS cp_identify_pain,
    source.cp_metrics                                                                      AS cp_metrics,
    source.cp_paper_process                                                                AS cp_paper_process,
    source.cp_partner                                                                      AS cp_partner,
    source.cp_review_notes                                                                 AS cp_review_notes,
    source.cp_risks                                                                        AS cp_risks,
    source.cp_score                                                                        AS cp_score,
    source.cp_use_cases                                                                    AS cp_use_cases,
    source.cp_value_driver                                                                 AS cp_value_driver,
    source.cp_why_do_anything_at_all                                                       AS cp_why_do_anything_at_all,
    source.cp_why_gitlab                                                                   AS cp_why_gitlab,
    source.cp_why_now                                                                      AS cp_why_now,

    -- Risks and Forecasts
    source.risk_reasons                                                                    AS risk_reasons,
    source.risk_type                                                                       AS risk_type,
    source.reason_for_loss                                                                 AS reason_for_loss,
    source.reason_for_loss_details                                                         AS reason_for_loss_details,
    source.renewal_forecast_health                                                         AS renewal_forecast_health,
    source.renewal_manager                                                                 AS renewal_manager,
    source.renewal_risk_category                                                           AS renewal_risk_category,
    source.vsa_start_date_net_arr                                                          AS vsa_start_date_net_arr,

    -- Miscellaneous
    source.deployment_preference                                                           AS deployment_preference,
    source.distributor                                                                     AS distributor,
    source.downgrade_reason                                                                AS downgrade_reason,
    source.downgrade_details                                                               AS downgrade_details,
    source.dr_partner_deal_type                                                            AS dr_partner_deal_type,
    source.dr_partner_engagement                                                           AS dr_partner_engagement,
    source.dr_primary_registration                                                         AS dr_primary_registration,
    source.dr_status                                                                       AS dr_status,
    source.edu_services_value                                                              AS edu_services_value,
    source.ga_client_id                                                                    AS ga_client_id,
    source.intended_product_tier                                                           AS intended_product_tier,
    source.investment_services_value                                                       AS investment_services_value,
    source.invoice_number                                                                  AS invoice_number,
    source.iqm_submitted_by_role                                                           AS iqm_submitted_by_role,
    source.critical_deal_flag                                                              AS critical_deal_flag,
    source.fpa_master_bookings_flag                                                        AS fpa_master_bookings_flag,
    source.qsr_notes                                                                       AS qsr_notes,
    source.qsr_status                                                                      AS qsr_status,
    source.reason_for_loss                                                                 AS reason_for_loss,
    source.reason_for_loss_details                                                         AS reason_for_loss_details,
    source.forecast_category_name                                                          AS forecast_category_name,
    source.forecasted_churn_for_clari                                                      AS forecasted_churn_for_clari,
    source.vsa_status                                                                      AS vsa_status,
    source.valid_deal_count                                                                AS valid_deal_count,
    source.user_area_stamped                                                               AS user_area_stamped,
    source.user_business_unit_stamped                                                      AS user_business_unit_stamped,
    source.user_geo_stamped                                                                AS user_geo_stamped,
    source.user_region_stamped                                                             AS user_region_stamped,
    source.user_segment                                                                    AS user_segment,
    source.next_steps                                                                      AS next_steps,
    source.qsr_notes                                                                       AS qsr_notes,
    source.qsr_status                                                                      AS qsr_status,
    source.vsa_end_date                                                                    AS vsa_end_date,
    source.vsa_readout                                                                     AS vsa_readout,
    source.vsa_start_date                                                                  AS vsa_start_date,
    source.vsa_url                                                                         AS vsa_url,
    source.stage_name                                                                      AS stage_name,
    source.tam_notes                                                                       AS tam_notes,
    source.technical_evaluation_date                                                       AS technical_evaluation_date,
    source.total_contract_value                                                            AS total_contract_value,
    source.valid_deal_count                                                                AS valid_deal_count,
    source.won_arr_basis_for_clari                                                         AS won_arr_basis_for_clari,

    --metadata 
    
    source.dbt_valid_from                                                                  AS dbt_valid_from,
    source.dbt_valid_to                                                                    AS dbt_valid_to,    
    CONVERT_TIMEZONE('America/Los_Angeles', CONVERT_TIMEZONE('UTC', CURRENT_TIMESTAMP()))  AS _last_dbt_run,
    source.dbt_scd_id                                                                      AS dbt_scd_id
  FROM source

)

SELECT *
FROM calculations
