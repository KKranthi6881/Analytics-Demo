{{ config(
    tags=["six_hourly"]
) }}

{{ config({
    "post-hook": "{{ missing_member_column(primary_key = 'dim_crm_user_id') }}"
    })
}}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    WHERE is_live = 1
    LIMIT 100

), sfdc_opportunity AS (

    SELECT 

      -- TO DO: check whether we could use any existing partner dims (or check RAW.SALESFORCE_V2_STITCH.PARTNER)


      -- Keys
      {{ dbt_utils.generate_surrogate_key(['dr_deal_id', 'fulfillment_partner', 'partner_account', 'partner_margin_percentage', 'partner_discount_calc', 'dr_status']) }} AS dim_partner_deal_sk,
      dr_deal_id, -- note that this is often null, hence we need to create a surrogate key above
      partner_account, -- seems to be id when fulfillment_partner is null
      fulfillment_partner, -- seems to be id when partner_account is null
      
      -- Descriptive columns
      dr_status
      partner_initiated_opportunity,
      aggregate_partner,
      dr_partner_engagement,
      dr_partner_deal_type,
      partner_account_partner_track,
      resale_partner_track,
      calculated_partner_track,
      partner_discount,  -- potentially on the fact table for opportunity
      resale_partner_name,
      cp_partner,
      influence_partner,
      platform_partner,
      fulfillment_partner_account_name,
      is_focus_partner,
      partner_track,
      partner_discount_calc, -- potentially on the fact table for opportunity
      fulfillment_partner_partner_track,
      partner_account_account_name,
      partner_margin_percentage, -- potentially on the fact table for opportunity

    FROM prep_crm_opportunity


)
SELECT *
FROM sfdc_opportunity