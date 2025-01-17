{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
      ('prep_crm_opportunity', 'prep_crm_opportunity')
]) }}

, sfdc_opportunity AS (

    SELECT *
    FROM prep_crm_opportunity
    WHERE is_live = 1

), final AS (

    SELECT DISTINCT
      -- Surrogate Key
      {{ dbt_utils.generate_surrogate_key(['crm_opp_owner_stamped_name', 'crm_account_owner_stamped_name', 'sao_crm_opp_owner_sales_segment_stamped', 'sao_crm_opp_owner_sales_segment_stamped_grouped', 'sao_crm_opp_owner_geo_stamped', 'sao_crm_opp_owner_region_stamped', 'sao_crm_opp_owner_area_stamped', 'sao_crm_opp_owner_segment_region_stamped_grouped', 'sao_crm_opp_owner_sales_segment_geo_region_area_stamped', 'crm_opp_owner_user_role_type_stamped', 'crm_opp_owner_sales_segment_geo_region_area_stamped']) }} AS dim_crm_opportunity_owner_stamped_at_sao_sk,
      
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

    FROM sfdc_opportunity

)
SELECT *
FROM final