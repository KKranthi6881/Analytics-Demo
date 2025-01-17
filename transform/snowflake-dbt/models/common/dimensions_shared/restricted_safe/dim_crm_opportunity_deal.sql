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
      {{ dbt_utils.generate_surrogate_key(['deal_path', 'opportunity_deal_size', 'deal_category', 'deal_group', 'deal_size', 'calculated_deal_size', 'deal_path_engagement', 'critical_deal_flag']) }} AS dim_crm_opportunity_deal_sk,
      
      -- Deal information
      deal_path,
      opportunity_deal_size,
      deal_category,
      deal_group,
      deal_size,
      calculated_deal_size,
      deal_path_engagement,
      critical_deal_flag,

    FROM sfdc_opportunity

)
SELECT *
FROM final