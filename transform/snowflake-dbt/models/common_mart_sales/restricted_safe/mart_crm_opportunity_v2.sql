{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('dim_crm_account','dim_crm_account'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy')

]) }},

dim_crm_account_base AS (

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

    {# ('dim_sales_qualified_source','dim_sales_qualified_source'),
    ('dim_order_type','dim_order_type'),
    ('dim_deal_path','dim_deal_path'),
    ('dim_dr_partner_engagement', 'dim_dr_partner_engagement'),
    ('dim_alliance_type', 'dim_alliance_type_scd'),
    ('dim_channel_type', 'dim_channel_type'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy'),
    ('dim_crm_user', 'dim_crm_user') #}

{# WITH 


dim_crm_user_hierarchy_base AS (

  SELECT
    dim_crm_user_hierarchy_sk,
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

), #}


fct_dates_combined AS (

  SELECT 
  {{ get_date_fields_for_opportunities([
      'created_date_id',
      'sales_accepted_date_id',
      'sales_qualified_date_id',
      'close_date_id',
      'arr_created_date_id',
      'last_activity_date_id',
      'sales_last_activity_date_id',
      'subscription_start_date_id',
      'subscription_end_date_id',
      'technical_evaluation_date_id',
      'stage_0_pending_acceptance_date_id',
      'stage_1_discovery_date_id',
      'stage_2_scoping_date_id',
      'stage_3_technical_evaluation_date_id',
      'stage_4_proposal_date_id',
      'stage_5_negotiating_date_id',
      'stage_6_awaiting_signature_date_id',
      'stage_6_closed_won_date_id',
      'stage_6_closed_lost_date_id'
  ]) }}

),


combined as (

SELECT
  fct_crm_opportunity.dim_crm_opportunity_id,
  {{ dbt_utils.star(from=ref('dim_crm_opportunity',v=2), except=['dim_crm_opportunity_id','sqs_bucket_engagement']) }},
  {{ dbt_utils.star(from=ref('dim_crm_opportunity_flags'), except=['dim_crm_opportunity_flags_sk']) }},
  
    -- Account fields
    dim_crm_account_base.*,

    -- User Hierarchy fields
    dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk,
    dim_crm_user_hierarchy.crm_user_sales_segment                 AS report_segment,
    dim_crm_user_hierarchy.crm_user_geo                           AS report_geo,
    dim_crm_user_hierarchy.crm_user_region                        AS report_region,
    dim_crm_user_hierarchy.crm_user_area                          AS report_area,
    dim_crm_user_hierarchy.crm_user_business_unit                 AS report_business_unit,
    dim_crm_user_hierarchy.crm_user_role_name                     AS report_role_name,
    dim_crm_user_hierarchy.crm_user_role_level_1                  AS report_role_level_1,
    dim_crm_user_hierarchy.crm_user_role_level_2                  AS report_role_level_2,
    dim_crm_user_hierarchy.crm_user_role_level_3                  AS report_role_level_3,
    dim_crm_user_hierarchy.crm_user_role_level_4                  AS report_role_level_4,
    dim_crm_user_hierarchy.crm_user_role_level_5                  AS report_role_level_5,
    dim_crm_user_hierarchy.pipe_council_grouping,
  {# dim_crm_account_base.*,
  dim_crm_user_hierarchy_base.*, #}

    -- Sales Qualified Source fields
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
  {{ dbt_utils.star(from=ref('fct_crm_opportunity',v=2), 
                    except=['crm_opportunity_snapshot_id','snapshot_id','dim_crm_opportunity_id',
                            'created_date_id', 'sales_accepted_date_id', 'sales_qualified_date_id', 'close_date_id', 'arr_created_date_id', 'last_activity_date_id', 
                            'sales_last_activity_date_id', 'subscription_start_date_id', 'subscription_end_date_id', 'stage_0_pending_acceptance_date_id', 
                            'stage_1_discovery_date_id', 'stage_2_scoping_date_id', 'stage_3_technical_evaluation_date_id', 'stage_4_proposal_date_id', 
                            'stage_5_negotiating_date_id', 'stage_6_awaiting_signature_date_id', 'stage_6_closed_won_date_id', 'stage_6_closed_lost_date_id',
                            'dim_crm_opportunity_flags_sk','dim_crm_opportunity_partner_sk','dim_crm_command_plan_sk','dim_crm_opportunity_source_and_path_sk',
                            'dim_crm_opportunity_deal_sk','dim_crm_account_id', 'dim_crm_user_hierarchy_sk','dim_sales_qualified_source_id']) }}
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
  LEFT JOIN dim_crm_user_hierarchy
    ON fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk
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