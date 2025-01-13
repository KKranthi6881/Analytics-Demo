{{ config(
    tags=["six_hourly"]
) }}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 1
    LIMIT 100

), sfdc_opportunity AS (

  SELECT 
    -- Surrogate key 
    {{ dbt_utils.generate_surrogate_key([ 'dr_deal_id','partner_account','fulfillment_partner','dr_status','partner_initiated_opportunity','aggregate_partner','dr_partner_engagement','dr_partner_deal_type','partner_account_partner_track','resale_partner_track','calculated_partner_track','partner_discount','resale_partner_name','cp_partner','influence_partner','platform_partner','fulfillment_partner_account_name','is_focus_partner','partner_track','partner_discount_calc','fulfillment_partner_partner_track','partner_account_account_name','partner_margin_percentage' ]) }} AS dim_partner_deal_sk,
  
    -- Identifiers
    dr_deal_id,
    
    -- Partner Accounts and Names
    partner_account,
    partner_account_account_name,
    fulfillment_partner,
    fulfillment_partner_account_name,
    resale_partner_name,
    influence_partner,
    platform_partner,
    aggregate_partner,
    cp_partner,
    
    -- Partner Classifications
    partner_track,
    partner_account_partner_track,
    fulfillment_partner_partner_track,
    resale_partner_track,
    calculated_partner_track,
    is_focus_partner,
    
    -- Deal Classification
    dr_status,        
    partner_initiated_opportunity,
    dr_partner_engagement,
    dr_partner_deal_type,

    -- Financial Terms
    partner_discount,
    partner_discount_calc,
    partner_margin_percentage

  FROM prep_crm_opportunity

)
SELECT *
FROM sfdc_opportunity