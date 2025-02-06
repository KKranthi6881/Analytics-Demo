{{ config(
    tags=["six_hourly"]
) }}


WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity',v=2)}}
    WHERE is_live = TRUE
    
), distinct_values AS (

  SELECT DISTINCT

     -- Partner fields 
    dr_partner_deal_type,
    dr_partner_engagement,
    aggregate_partner,
    resale_partner_name,
    partner_initiated_opportunity,
    calculated_partner_track

  FROM prep_crm_opportunity

)
SELECT 
  {{ dbt_utils.generate_surrogate_key(['dr_partner_deal_type','dr_partner_engagement', 'aggregate_partner', 'resale_partner_name', 'partner_initiated_opportunity', 'calculated_partner_track']) }} AS dim_crm_opportunity_partner_sk,
  *
FROM distinct_values
