{{ config(
    tags=["six_hourly"]
) }}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity',v=2)}}
    WHERE dbt_valid_to IS NULL -- most recent snapshot 

), distinct_values AS (

    SELECT DISTINCT
      -- Opportunity Owner Stamped fields at date of Sales Accepted Opportunity
      crm_opp_owner_stamped_name,
      crm_account_owner_stamped_name,
      sao_crm_opp_owner_sales_segment_stamped,
      sao_crm_opp_owner_sales_segment_stamped_grouped,
      sao_crm_opp_owner_geo_stamped,
      sao_crm_opp_owner_region_stamped,
      sao_crm_opp_owner_area_stamped,
      sao_crm_opp_owner_segment_region_stamped_grouped,
      sao_crm_opp_owner_sales_segment_geo_region_area_stamped,
      crm_opp_owner_user_role_type_stamped,
      crm_opp_owner_sales_segment_geo_region_area_stamped

    FROM prep_crm_opportunity

)
SELECT 
  {{ dbt_utils.generate_surrogate_key(['crm_opp_owner_stamped_name', 'crm_account_owner_stamped_name', 'sao_crm_opp_owner_sales_segment_stamped', 'sao_crm_opp_owner_sales_segment_stamped_grouped', 'sao_crm_opp_owner_geo_stamped', 'sao_crm_opp_owner_region_stamped', 'sao_crm_opp_owner_area_stamped', 'sao_crm_opp_owner_segment_region_stamped_grouped', 'sao_crm_opp_owner_sales_segment_geo_region_area_stamped', 'crm_opp_owner_user_role_type_stamped', 'crm_opp_owner_sales_segment_geo_region_area_stamped']) }} AS dim_crm_opportunity_owner_stamped_at_sao_sk,
  *
FROM distinct_values