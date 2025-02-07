{{ config(
    tags=["six_hourly"]
) }}


    {# ('dim_sales_qualified_source','dim_sales_qualified_source'),
    ('dim_order_type','dim_order_type'),
    ('dim_deal_path','dim_deal_path'),
    ('dim_dr_partner_engagement', 'dim_dr_partner_engagement'),
    ('dim_alliance_type', 'dim_alliance_type_scd'),
    ('dim_channel_type', 'dim_channel_type'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy'),
    ('dim_crm_user', 'dim_crm_user') #}

WITH dim_crm_account_base AS (

  SELECT 
    dim_crm_account_id,
    crm_account_name,
    parent_crm_account_name,
    parent_crm_account_sales_segment,
    parent_crm_account_geo,
    parent_crm_account_geo_pubsec_segment,
    parent_crm_account_territory,
    parent_crm_account_region,
    parent_crm_account_area,
    parent_crm_account_business_unit,
    parent_crm_account_role_type,
    parent_crm_account_max_family_employee,
    parent_crm_account_upa_country,
    parent_crm_account_upa_state,
    parent_crm_account_upa_city,
    parent_crm_account_upa_street,
    parent_crm_account_upa_postal_code,
    owner_role                                    AS account_user_role,
    crm_account_employee_count,
    crm_account_gtm_strategy,
    crm_account_focus_account,
    crm_account_zi_technologies,
    is_jihu_account,
    admin_manual_source_number_of_employees,
    admin_manual_source_account_address,
    parent_crm_account_lam_dev_count
  FROM {{ ref('dim_crm_account') }} 
  
),

dim_crm_user_hierarchy_base AS (

  SELECT
    dim_crm_user_hierarchy_sk,

  -- User Hierarchy
    crm_user_sales_segment                 AS report_segment,
    crm_user_geo                           AS report_geo,
    crm_user_region                        AS report_region,
    crm_user_area                          AS report_area,
    crm_user_business_unit                 AS report_business_unit,
    crm_user_role_name                     AS report_role_name,
    crm_user_role_level_1                  AS report_role_level_1,
    crm_user_role_level_2                  AS report_role_level_2,
    crm_user_role_level_3                  AS report_role_level_3,
    crm_user_role_level_4                  AS report_role_level_4,
    crm_user_role_level_5                  AS report_role_level_5,
    pipe_council_grouping
  FROM {{ ref('dim_crm_user_hierarchy') }}

),


date_info AS (

  SELECT
    date_id,
    date_actual,
    first_day_of_month,
    first_day_of_fiscal_quarter,
    fiscal_quarter_name_fy,
    fiscal_year
  FROM {{ ref('dim_date') }}

),

fct_crm_opportunity_date_ids AS (

  SELECT  
    crm_opportunity_snapshot_id,
    -- Key Dates
    created_date_id,
    sales_accepted_date_id,
    sales_qualified_date_id,
    close_date_id,
    arr_created_date_id,
    last_activity_date_id,
    sales_last_activity_date_id,
    subscription_start_date_id,
    subscription_end_date_id,
    technical_evaluation_date_id,

    -- Stage Progression Dates
    stage_0_pending_acceptance_date_id,
    stage_1_discovery_date_id,
    stage_2_scoping_date_id,
    stage_3_technical_evaluation_date_id,
    stage_4_proposal_date_id,
    stage_5_negotiating_date_id,
    stage_6_awaiting_signature_date_id,
    stage_6_closed_won_date_id,
    stage_6_closed_lost_date_id
  FROM {{ ref('fct_crm_opportunity',v=2) }}

),

fct_dates_combined AS (

  SELECT 
    fct_crm_opportunity_date_ids.crm_opportunity_snapshot_id,
    created_date.date_actual                                      AS created_date,
    created_date.first_day_of_month                               AS created_month,
    created_date.first_day_of_fiscal_quarter                      AS created_fiscal_quarter_date,
    created_date.fiscal_quarter_name_fy                           AS created_fiscal_quarter_name,
    created_date.fiscal_year                                      AS created_fiscal_year,
    sales_accepted_date.date_actual                               AS sales_accepted_date,
    sales_accepted_date.first_day_of_month                        AS sales_accepted_month,
    sales_accepted_date.first_day_of_fiscal_quarter               AS sales_accepted_fiscal_quarter_date,
    sales_accepted_date.fiscal_quarter_name_fy                    AS sales_accepted_fiscal_quarter_name,
    sales_accepted_date.fiscal_year                               AS sales_accepted_fiscal_year,
    close_date.date_actual                                        AS close_date,
    close_date.first_day_of_month                                 AS close_month,
    close_date.first_day_of_fiscal_quarter                        AS close_fiscal_quarter_date,
    close_date.fiscal_quarter_name_fy                             AS close_fiscal_quarter_name,
    close_date.fiscal_year                                        AS close_fiscal_year,
    stage_0_pending_acceptance_date.date_actual                   AS stage_0_pending_acceptance_date,
    stage_0_pending_acceptance_date.first_day_of_month            AS stage_0_pending_acceptance_month,
    stage_0_pending_acceptance_date.first_day_of_fiscal_quarter   AS stage_0_pending_acceptance_fiscal_quarter_date,
    stage_0_pending_acceptance_date.fiscal_quarter_name_fy        AS stage_0_pending_acceptance_fiscal_quarter_name,
    stage_0_pending_acceptance_date.fiscal_year                   AS stage_0_pending_acceptance_fiscal_year,
    stage_1_discovery_date.date_actual                            AS stage_1_discovery_date,
    stage_1_discovery_date.first_day_of_month                     AS stage_1_discovery_month,
    stage_1_discovery_date.first_day_of_fiscal_quarter            AS stage_1_discovery_fiscal_quarter_date,
    stage_1_discovery_date.fiscal_quarter_name_fy                 AS stage_1_discovery_fiscal_quarter_name,
    stage_1_discovery_date.fiscal_year                            AS stage_1_discovery_fiscal_year,
    stage_2_scoping_date.date_actual                              AS stage_2_scoping_date,
    stage_2_scoping_date.first_day_of_month                       AS stage_2_scoping_month,
    stage_2_scoping_date.first_day_of_fiscal_quarter              AS stage_2_scoping_fiscal_quarter_date,
    stage_2_scoping_date.fiscal_quarter_name_fy                   AS stage_2_scoping_fiscal_quarter_name,
    stage_2_scoping_date.fiscal_year                              AS stage_2_scoping_fiscal_year,
    stage_3_technical_evaluation_date.date_actual                 AS stage_3_technical_evaluation_date,
    stage_3_technical_evaluation_date.first_day_of_month          AS stage_3_technical_evaluation_month,
    stage_3_technical_evaluation_date.first_day_of_fiscal_quarter AS stage_3_technical_evaluation_fiscal_quarter_date,
    stage_3_technical_evaluation_date.fiscal_quarter_name_fy      AS stage_3_technical_evaluation_fiscal_quarter_name,
    stage_3_technical_evaluation_date.fiscal_year                 AS stage_3_technical_evaluation_fiscal_year,
    stage_4_proposal_date.date_actual                             AS stage_4_proposal_date,
    stage_4_proposal_date.first_day_of_month                      AS stage_4_proposal_month,
    stage_4_proposal_date.first_day_of_fiscal_quarter             AS stage_4_proposal_fiscal_quarter_date,
    stage_4_proposal_date.fiscal_quarter_name_fy                  AS stage_4_proposal_fiscal_quarter_name,
    stage_4_proposal_date.fiscal_year                             AS stage_4_proposal_fiscal_year,
    stage_5_negotiating_date.date_actual                          AS stage_5_negotiating_date,
    stage_5_negotiating_date.first_day_of_month                   AS stage_5_negotiating_month,
    stage_5_negotiating_date.first_day_of_fiscal_quarter          AS stage_5_negotiating_fiscal_quarter_date,
    stage_5_negotiating_date.fiscal_quarter_name_fy               AS stage_5_negotiating_fiscal_quarter_name,
    stage_5_negotiating_date.fiscal_year                          AS stage_5_negotiating_fiscal_year,
    stage_6_awaiting_signature_date.date_actual                   AS stage_6_awaiting_signature_date_date,
    stage_6_awaiting_signature_date.first_day_of_month            AS stage_6_awaiting_signature_date_month,
    stage_6_awaiting_signature_date.first_day_of_fiscal_quarter   AS stage_6_awaiting_signature_date_fiscal_quarter_date,
    stage_6_awaiting_signature_date.fiscal_quarter_name_fy        AS stage_6_awaiting_signature_date_fiscal_quarter_name,
    stage_6_awaiting_signature_date.fiscal_year                   AS stage_6_awaiting_signature_date_fiscal_year,
    stage_6_closed_won_date.date_actual                           AS stage_6_closed_won_date,
    stage_6_closed_won_date.first_day_of_month                    AS stage_6_closed_won_month,
    stage_6_closed_won_date.first_day_of_fiscal_quarter           AS stage_6_closed_won_fiscal_quarter_date,
    stage_6_closed_won_date.fiscal_quarter_name_fy                AS stage_6_closed_won_fiscal_quarter_name,
    stage_6_closed_won_date.fiscal_year                           AS stage_6_closed_won_fiscal_year,
    stage_6_closed_lost_date.date_actual                          AS stage_6_closed_lost_date,
    stage_6_closed_lost_date.first_day_of_month                   AS stage_6_closed_lost_month,
    stage_6_closed_lost_date.first_day_of_fiscal_quarter          AS stage_6_closed_lost_fiscal_quarter_date,
    stage_6_closed_lost_date.fiscal_quarter_name_fy               AS stage_6_closed_lost_fiscal_quarter_name,
    stage_6_closed_lost_date.fiscal_year                          AS stage_6_closed_lost_fiscal_year,
    subscription_start_date.date_actual                           AS subscription_start_date,
    subscription_start_date.first_day_of_month                    AS subscription_start_month,
    subscription_start_date.first_day_of_fiscal_quarter           AS subscription_start_fiscal_quarter_date,
    subscription_start_date.fiscal_quarter_name_fy                AS subscription_start_fiscal_quarter_name,
    subscription_start_date.fiscal_year                           AS subscription_start_fiscal_year,
    subscription_end_date.date_actual                             AS subscription_end_date,
    subscription_end_date.first_day_of_month                      AS subscription_end_month,
    subscription_end_date.first_day_of_fiscal_quarter             AS subscription_end_fiscal_quarter_date,
    subscription_end_date.fiscal_quarter_name_fy                  AS subscription_end_fiscal_quarter_name,
    subscription_end_date.fiscal_year                             AS subscription_end_fiscal_year,
    sales_qualified_date.date_actual                              AS sales_qualified_date,
    sales_qualified_date.first_day_of_month                       AS sales_qualified_month,
    sales_qualified_date.first_day_of_fiscal_quarter              AS sales_qualified_fiscal_quarter_date,
    sales_qualified_date.fiscal_quarter_name_fy                   AS sales_qualified_fiscal_quarter_name,
    sales_qualified_date.fiscal_year                              AS sales_qualified_fiscal_year,
    last_activity_date.date_actual                                AS last_activity_date,
    last_activity_date.first_day_of_month                         AS last_activity_month,
    last_activity_date.first_day_of_fiscal_quarter                AS last_activity_fiscal_quarter_date,
    last_activity_date.fiscal_quarter_name_fy                     AS last_activity_fiscal_quarter_name,
    last_activity_date.fiscal_year                                AS last_activity_fiscal_year,
    sales_last_activity_date.date_actual                          AS sales_last_activity_date,
    sales_last_activity_date.first_day_of_month                   AS sales_last_activity_month,
    sales_last_activity_date.first_day_of_fiscal_quarter          AS sales_last_activity_fiscal_quarter_date,
    sales_last_activity_date.fiscal_quarter_name_fy               AS sales_last_activity_fiscal_quarter_name,
    sales_last_activity_date.fiscal_year                          AS sales_last_activity_fiscal_year,
    technical_evaluation_date.date_actual                         AS technical_evaluation_date,
    technical_evaluation_date.first_day_of_month                  AS technical_evaluation_month,
    technical_evaluation_date.first_day_of_fiscal_quarter         AS technical_evaluation_fiscal_quarter_date,
    technical_evaluation_date.fiscal_quarter_name_fy              AS technical_evaluation_fiscal_quarter_name,
    technical_evaluation_date.fiscal_year                         AS technical_evaluation_fiscal_year,
    arr_created_date.date_actual                                  AS arr_created_date,
    arr_created_date.first_day_of_month                           AS arr_created_month,
    arr_created_date.first_day_of_fiscal_quarter                  AS arr_created_fiscal_quarter_date,
    arr_created_date.fiscal_quarter_name_fy                       AS arr_created_fiscal_quarter_name,
    arr_created_date.fiscal_year                                  AS arr_created_fiscal_year,
    arr_created_date.date_actual                                  AS pipeline_created_date,
    arr_created_date.first_day_of_month                           AS pipeline_created_month,
    arr_created_date.first_day_of_fiscal_quarter                  AS pipeline_created_fiscal_quarter_date,
    arr_created_date.fiscal_quarter_name_fy                       AS pipeline_created_fiscal_quarter_name,
    arr_created_date.fiscal_year                                  AS pipeline_created_fiscal_year,
    arr_created_date.date_actual                                  AS net_arr_created_date,
    arr_created_date.first_day_of_month                           AS net_arr_created_month,
    arr_created_date.first_day_of_fiscal_quarter                  AS net_arr_created_fiscal_quarter_date,
    arr_created_date.fiscal_quarter_name_fy                       AS net_arr_created_fiscal_quarter_name,
    arr_created_date.fiscal_year                                  AS net_arr_created_fiscal_year
FROM fct_crm_opportunity_date_ids
 LEFT JOIN date_info AS close_date
    ON fct_crm_opportunity_date_ids.close_date_id = close_date.date_id
  {# LEFT JOIN date_info
    ON fct_crm_opportunity_date_ids.dim_crm_current_account_set_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk #}
  LEFT JOIN date_info AS created_date
    ON fct_crm_opportunity_date_ids.created_date_id = created_date.date_id
  LEFT JOIN date_info AS sales_accepted_date
    ON fct_crm_opportunity_date_ids.sales_accepted_date_id = sales_accepted_date.date_id
  LEFT JOIN date_info AS stage_0_pending_acceptance_date
    ON fct_crm_opportunity_date_ids.stage_0_pending_acceptance_date_id = stage_0_pending_acceptance_date.date_id
  LEFT JOIN date_info AS stage_1_discovery_date
    ON fct_crm_opportunity_date_ids.stage_1_discovery_date_id = stage_1_discovery_date.date_id
  LEFT JOIN date_info AS stage_2_scoping_date
    ON fct_crm_opportunity_date_ids.stage_2_scoping_date_id = stage_2_scoping_date.date_id
  LEFT JOIN date_info AS stage_3_technical_evaluation_date
    ON fct_crm_opportunity_date_ids.stage_3_technical_evaluation_date_id = stage_3_technical_evaluation_date.date_id
  LEFT JOIN date_info AS stage_4_proposal_date
    ON fct_crm_opportunity_date_ids.stage_4_proposal_date_id = stage_4_proposal_date.date_id
  LEFT JOIN date_info AS stage_5_negotiating_date
    ON fct_crm_opportunity_date_ids.stage_5_negotiating_date_id = stage_5_negotiating_date.date_id
  LEFT JOIN date_info AS stage_6_awaiting_signature_date
    ON fct_crm_opportunity_date_ids.stage_6_awaiting_signature_date_id = stage_6_awaiting_signature_date.date_id
  LEFT JOIN date_info AS stage_6_closed_won_date
    ON fct_crm_opportunity_date_ids.stage_6_closed_won_date_id = stage_6_closed_won_date.date_id
  LEFT JOIN date_info AS stage_6_closed_lost_date
    ON fct_crm_opportunity_date_ids.stage_6_closed_lost_date_id = stage_6_closed_lost_date.date_id
  LEFT JOIN date_info AS subscription_start_date
    ON fct_crm_opportunity_date_ids.subscription_start_date_id = subscription_start_date.date_id
  LEFT JOIN date_info AS subscription_end_date
    ON fct_crm_opportunity_date_ids.subscription_end_date_id = subscription_end_date.date_id
  LEFT JOIN date_info AS sales_qualified_date
    ON fct_crm_opportunity_date_ids.sales_qualified_date_id = sales_qualified_date.date_id
  LEFT JOIN date_info AS last_activity_date
    ON fct_crm_opportunity_date_ids.last_activity_date_id = last_activity_date.date_id
  LEFT JOIN date_info AS sales_last_activity_date
    ON fct_crm_opportunity_date_ids.sales_last_activity_date_id = sales_last_activity_date.date_id
  LEFT JOIN date_info AS technical_evaluation_date
    ON fct_crm_opportunity_date_ids.technical_evaluation_date_id = technical_evaluation_date.date_id
  LEFT JOIN date_info AS arr_created_date
    ON fct_crm_opportunity_date_ids.arr_created_date_id = arr_created_date.date_id

),


combined as (

SELECT
  fct_crm_opportunity.dim_crm_opportunity_id,
  {{ dbt_utils.star(from=ref('dim_crm_opportunity',v=2), except=['dim_crm_opportunity_id','sqs_bucket_engagement']) }},
  {{ dbt_utils.star(from=ref('dim_crm_opportunity_flags'), except=['dim_crm_opportunity_flags_sk']) }},
  
  dim_crm_account_base.*,
  dim_crm_user_hierarchy_base.*,

  dim_sales_qualified_source.sales_qualified_source_name,
  dim_sales_qualified_source.sales_qualified_source_grouped,
  dim_sales_qualified_source.sqs_bucket_engagement,
  {# dim_order_type.order_type_name                                       AS order_type,
  dim_order_type.order_type_grouped,
  dim_order_type_current.order_type_name                               AS order_type_current, #}



  {{ dbt_utils.star(from=ref('dim_crm_opportunity_partner'), except=['dim_crm_opportunity_partner_sk']) }},
  {{ dbt_utils.star(from=ref('dim_crm_command_plan'), except=['dim_crm_command_plan_sk']) }},
  {{ dbt_utils.star(from=ref('dim_crm_opportunity_source_and_path'), except=['dim_crm_opportunity_source_and_path_sk','sales_qualified_source_grouped']) }},
  {{ dbt_utils.star(from=ref('dim_crm_opportunity_deal'), except=['dim_crm_opportunity_deal_sk']) }},
  fct_dates_combined.*,
  {{ dbt_utils.star(from=ref('fct_crm_opportunity',v=2), except=['crm_opportunity_snapshot_id','snapshot_id','dim_crm_opportunity_id',
                                                                'created_date_id', 'sales_accepted_date_id', 'sales_qualified_date_id', 'close_date_id', 'arr_created_date_id', 'last_activity_date_id', 'sales_last_activity_date_id', 'subscription_start_date_id', 'subscription_end_date_id', 'stage_0_pending_acceptance_date_id', 'stage_1_discovery_date_id', 'stage_2_scoping_date_id', 'stage_3_technical_evaluation_date_id', 'stage_4_proposal_date_id', 'stage_5_negotiating_date_id', 'stage_6_awaiting_signature_date_id', 'stage_6_closed_won_date_id', 'stage_6_closed_lost_date_id',
                                                                'dim_crm_opportunity_flags_sk','dim_crm_opportunity_partner_sk','dim_crm_command_plan_sk','dim_crm_opportunity_source_and_path_sk','dim_crm_opportunity_deal_sk',
                                                                'dim_crm_account_id', 'dim_crm_user_hierarchy_sk','dim_sales_qualified_source_id']) }}
FROM {{ ref('fct_crm_opportunity',v=2) }} AS fct_crm_opportunity
  LEFT JOIN fct_dates_combined 
    ON fct_crm_opportunity.crm_opportunity_snapshot_id = fct_dates_combined.crm_opportunity_snapshot_id
  LEFT JOIN {{ ref('dim_crm_opportunity_flags') }} AS dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  LEFT JOIN {{ ref('dim_crm_opportunity_partner') }} AS dim_crm_opportunity_partner
    ON fct_crm_opportunity.dim_crm_opportunity_partner_sk = dim_crm_opportunity_partner.dim_crm_opportunity_partner_sk
  LEFT JOIN {{ ref('dim_crm_command_plan') }} AS dim_crm_command_plan
    ON fct_crm_opportunity.dim_crm_command_plan_sk = dim_crm_command_plan.dim_crm_command_plan_sk
  LEFT JOIN {{ ref('dim_crm_opportunity_source_and_path') }} AS dim_crm_opportunity_source_and_path
    ON fct_crm_opportunity.dim_crm_opportunity_source_and_path_sk = dim_crm_opportunity_source_and_path.dim_crm_opportunity_source_and_path_sk
  LEFT JOIN {{ ref('dim_crm_opportunity_deal') }} AS dim_crm_opportunity_deal
    ON fct_crm_opportunity.dim_crm_opportunity_deal_sk = dim_crm_opportunity_deal.dim_crm_opportunity_deal_sk
  LEFT JOIN  {{ ref('dim_crm_opportunity',v=2) }} AS dim_crm_opportunity
    ON fct_crm_opportunity.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_account_base
    ON fct_crm_opportunity.dim_crm_account_id = dim_crm_account_base.dim_crm_account_id
  LEFT JOIN dim_crm_user_hierarchy_base
    ON fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk = dim_crm_user_hierarchy_base.dim_crm_user_hierarchy_sk
  LEFT JOIN {{ ref('dim_sales_qualified_source') }} AS dim_sales_qualified_source
    ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
  {# LEFT JOIN {{ ref('dim_order_type') }} AS order_type
    ON fct_crm_opportunity.dim_order_type_id = dim_order_type.dim_order_type_id #}
      {# LEFT JOIN dim_deal_path
    ON fct_crm_opportunity.dim_deal_path_id = dim_deal_path.dim_deal_path_id #}
)
SELECT *
FROM combined


  {# 
  
  -- Order Type
  dim_deal_path.deal_path_name,

  dim_dr_partner_engagement.dr_partner_engagement_name,

  dim_alliance_type.alliance_type_name,
  dim_alliance_type.alliance_type_short_name,
  
  dim_channel_type.channel_type_name,




  dim_crm_user.user_name                                               AS opportunity_owner, #}


-- sales qualified source cmopare dim with source_and_path
-- order_type compare with dim and fields in existing tables
-- clean up fact table
-- add keyed nulls from v1 fact table
-- consider date macro
-- consider pulling direclty from account and user hierarchy dimensions rather than having base table