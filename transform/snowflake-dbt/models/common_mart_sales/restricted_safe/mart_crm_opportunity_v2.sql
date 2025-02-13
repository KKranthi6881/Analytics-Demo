{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('dim_crm_account','dim_crm_account'),
    ('dim_crm_user_hierarchy', 'dim_crm_user_hierarchy'),
    ('dim_crm_opportunity_flags', 'dim_crm_opportunity_flags'),
    ('dim_crm_opportunity_partner', 'dim_crm_opportunity_partner'),
    ('dim_crm_command_plan', 'dim_crm_command_plan'),
    ('dim_crm_opportunity_source_and_path', 'dim_crm_opportunity_source_and_path'),
    ('dim_sales_qualified_source', 'dim_sales_qualified_source'),
    ('dim_crm_opportunity_deal', 'dim_crm_opportunity_deal'),
    ('dim_order_type','dim_order_type'),
    ('dim_alliance_type', 'dim_alliance_type_scd'),
    ('dim_channel_type','dim_channel_type'),
    ('dim_sales_dev_user_hierarchy','dim_sales_dev_user_hierarchy')
]) }},

dim_crm_opportunity AS (

  SELECT *
  FROM {{ ref('dim_crm_opportunity', v=2) }}

),

fct_crm_opportunity AS (

  SELECT *
  FROM {{ ref('fct_crm_opportunity', v=2) }}

),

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
    parent_crm_account_lam_dev_count,
    gitlab_partner_program
  FROM dim_crm_account
  
),

fct_dates_combined AS (

  {{ get_date_fields_for_opportunities([
    'created_date_id',
    'sales_accepted_date_id',
    'sales_qualified_date_id',
    'close_date_id',
    ('arr_created_date_id', 'arr_created'),
    ('arr_created_date_id', 'pipeline_created'),
    ('arr_created_date_id', 'net_arr_created'),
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
    ('stage_6_awaiting_signature_date_id','stage_6_awaiting_signature_date'),
    'stage_6_closed_won_date_id',
    'stage_6_closed_lost_date_id'
]) }}

),

dim_crm_user AS (

  SELECT 
    dim_crm_user_id,
    user_name
  FROM {{ ref('dim_crm_user') }}

),

combined as (

SELECT
  fct_crm_opportunity.dim_crm_opportunity_id,
  fct_crm_opportunity.dim_crm_user_id,
  {{ dbt_utils.star(from=ref('dim_crm_opportunity',v=2), except=['dim_crm_opportunity_id','sqs_bucket_engagement', 'order_type', 'order_type_current', 'parent_crm_account_geo']) }},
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

    -- Sales Qualified Source fields
    dim_sales_qualified_source.sales_qualified_source_name,
    dim_sales_qualified_source.sales_qualified_source_grouped,
    dim_sales_qualified_source.sqs_bucket_engagement,
    dim_order_type.order_type_name                                AS order_type,
    dim_order_type.order_type_grouped,
    dim_order_type_current.order_type_name                        AS order_type_current,

    dim_alliance_type.alliance_type_name,
    dim_alliance_type.alliance_type_short_name,
    dim_channel_type.channel_type_name,
    dim_crm_user.user_name                                        AS opportunity_owner,
    fct_crm_opportunity.dim_crm_user_id                           AS owner_id,

    dim_crm_opportunity_deal.deal_path                            AS deal_path_name,


    --sales dev hierarchy fields
    dim_sales_dev_user_hierarchy.sales_dev_rep_user_full_name,
    dim_sales_dev_user_hierarchy.sales_dev_rep_manager_full_name,
    dim_sales_dev_user_hierarchy.sales_dev_rep_leader_full_name,
    dim_sales_dev_user_hierarchy.sales_dev_rep_user_role_level_1,
    dim_sales_dev_user_hierarchy.sales_dev_rep_user_role_level_2,
    dim_sales_dev_user_hierarchy.sales_dev_rep_user_role_level_3,

    dim_crm_opportunity_partner.dr_partner_engagement             AS dr_partner_engagement_name,
    dim_crm_opportunity_partner.fulfillment_partner_account_name  AS fulfillment_partner_name,

    partner_account.crm_account_name                              AS partner_account_name,
    partner_account.gitlab_partner_program                        AS partner_gitlab_program,

    {# fulfillment_partner.crm_account_name                          AS fulfillment_partner_name, #}
  {{ dbt_utils.star(from=ref('dim_crm_opportunity_partner'), except=['dim_crm_opportunity_partner_sk']) }},
  {{ dbt_utils.star(from=ref('dim_crm_command_plan'), except=['dim_crm_command_plan_sk']) }},
  {{ dbt_utils.star(from=ref('dim_crm_opportunity_source_and_path'), except=['dim_crm_opportunity_source_and_path_sk','sales_qualified_source_grouped']) }},
  {{ dbt_utils.star(from=ref('dim_crm_opportunity_deal'), except=['dim_crm_opportunity_deal_sk', 'deal_path']) }},
  fct_dates_combined.*,
  {{ dbt_utils.star(from=ref('fct_crm_opportunity',v=2), 
      except=['crm_opportunity_snapshot_id','snapshot_id','dim_crm_opportunity_id',
              'created_date_id', 'sales_accepted_date_id', 'sales_qualified_date_id', 'close_date_id', 'arr_created_date_id', 'last_activity_date_id', 
              'sales_last_activity_date_id', 'subscription_start_date_id', 'subscription_end_date_id', 'stage_0_pending_acceptance_date_id', 
              'stage_1_discovery_date_id', 'stage_2_scoping_date_id', 'stage_3_technical_evaluation_date_id', 'stage_4_proposal_date_id', 
              'stage_5_negotiating_date_id', 'stage_6_awaiting_signature_date_id', 'stage_6_closed_won_date_id', 'stage_6_closed_lost_date_id',
              'dim_crm_opportunity_flags_sk','dim_crm_opportunity_partner_sk','dim_crm_command_plan_sk','dim_crm_opportunity_source_and_path_sk',
              'dim_crm_opportunity_deal_sk','dim_crm_account_id', 'dim_crm_user_hierarchy_sk','dim_sales_qualified_source_id', 'dim_order_type_id', 
              'dim_order_type_current_id', 'dim_dr_partner_engagement_id','dim_alliance_type_current_id','dim_alliance_type_id', 'dim_channel_type_id',
              'dim_crm_user_id']) }}
FROM fct_crm_opportunity
  LEFT JOIN fct_dates_combined 
    ON fct_crm_opportunity.crm_opportunity_snapshot_id = fct_dates_combined.crm_opportunity_snapshot_id
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  LEFT JOIN dim_crm_opportunity_partner
    ON fct_crm_opportunity.dim_crm_opportunity_partner_sk = dim_crm_opportunity_partner.dim_crm_opportunity_partner_sk
  LEFT JOIN dim_crm_command_plan
    ON fct_crm_opportunity.dim_crm_command_plan_sk = dim_crm_command_plan.dim_crm_command_plan_sk
  LEFT JOIN dim_crm_opportunity_source_and_path
    ON fct_crm_opportunity.dim_crm_opportunity_source_and_path_sk = dim_crm_opportunity_source_and_path.dim_crm_opportunity_source_and_path_sk
  LEFT JOIN dim_crm_opportunity_deal
    ON fct_crm_opportunity.dim_crm_opportunity_deal_sk = dim_crm_opportunity_deal.dim_crm_opportunity_deal_sk
  LEFT JOIN dim_crm_opportunity
    ON fct_crm_opportunity.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_account_base
    ON fct_crm_opportunity.dim_crm_account_id = dim_crm_account_base.dim_crm_account_id
  LEFT JOIN dim_crm_user_hierarchy
    ON fct_crm_opportunity.dim_crm_current_account_set_hierarchy_sk = dim_crm_user_hierarchy.dim_crm_user_hierarchy_sk
  LEFT JOIN dim_sales_qualified_source
    ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
  LEFT JOIN dim_order_type
    ON fct_crm_opportunity.dim_order_type_id = dim_order_type.dim_order_type_id
  LEFT JOIN dim_order_type AS dim_order_type_current
    ON fct_crm_opportunity.dim_order_type_current_id = dim_order_type_current.dim_order_type_id
  LEFT JOIN dim_alliance_type
    ON fct_crm_opportunity.dim_alliance_type_id = dim_alliance_type.dim_alliance_type_id
  LEFT JOIN dim_channel_type
    ON fct_crm_opportunity.dim_channel_type_id = dim_channel_type.dim_channel_type_id
  LEFT JOIN dim_crm_user
    ON fct_crm_opportunity.dim_crm_user_id = dim_crm_user.dim_crm_user_id
  LEFT JOIN dim_sales_dev_user_hierarchy
    ON fct_crm_opportunity.dim_crm_person_id = dim_sales_dev_user_hierarchy.dim_crm_user_id
    AND fct_dates_combined.stage_1_discovery_date = dim_sales_dev_user_hierarchy.snapshot_date
  {# LEFT JOIN dim_crm_account_base AS fulfillment_partner
    ON dim_crm_opportunity_partner.fulfillment_partner = fulfillment_partner.dim_crm_account_id #}
  LEFT JOIN dim_crm_account_base AS partner_account
    ON dim_crm_opportunity_partner.partner_account = partner_account.dim_crm_account_id
)
SELECT *
FROM combined




-- sales qualified source cmopare dim with source_and_path

-- add keyed nulls from v1 fact table
-- see if there are fields to be pulled from joining on the dimensions rather than the fact
-- add valid "6bb61e3b7bce0931da574d19d1d82c88	Missing deal_path_name" to new dimensions; can just be separate CTE containing those nulls in each dimension
-- consider having explicit column references e.g. table.column
-- tidy up formatting
-- check surrogate keys match between how they are generated on mart and dimension
-- do column comparison with v1 and v2 fact tables
-- consider getting fulfilment partner details only from dim_crm_opportunity_partner - check for differences because we do have fulfillment_partner_account_name