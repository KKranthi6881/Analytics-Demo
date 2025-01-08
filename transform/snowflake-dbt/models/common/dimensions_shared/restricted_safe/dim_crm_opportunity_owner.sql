{{ config(
    tags=["six_hourly"]
) }}

{# ================================================================================================

Seems we don't need this dimension as we can rely on dim_crm_user

================================================================================================ #}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 1
    limit 100

), opportunity_owners AS (

    SELECT 

      -- TO DO: Plan A check whether we can pull from dim_crm_user, in which case potentially we wouldn't need a separate dimension. Could just use that for the mart table

      -- Keys
      dim_crm_user_id AS dim_crm_opportunity_owner_sk, -- in prep_crm_opportunity we use sfdc_opportunity_snapshots_source.owner_id = sfdc_user_snapshot.dim_crm_user_id along with joining on snapshot dates

      -- Descriptive columns

      opportunity_owner, -- originally from sfdc_opportunity_snapshots_source. Could get from dim_crm_user. In mart_crm_opportunity we use dim_crm_user.user_name
      opportunity_owner_department, -- originally from sfdc_opportunity_snapshots_source, but could get from dim_crm_user
      opportunity_owner_manager, -- originally from sfdc_opportunity_snapshots_source, but could get from dim_crm_user
      opportunity_owner_role, -- originally from prep_crm_user_daily_snapshot, but could get from dim_crm_user at field user_role_name
      opportunity_owner_title -- originally from prep_crm_user_daily_snapshot, but could get from dim_crm_user

      {# opportunity_owner_user_segment  #} -- see CASE statement in prep_crm_opportunity, uses sfdc_opportunity_snapshots_source and prep_crm_account_daily_snapshot
      
    FROM prep_crm_opportunity

)
SELECT *
FROM opportunity_owners