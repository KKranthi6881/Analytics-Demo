{{ config(
    tags=["six_hourly"]
) }}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity',v=2)}}
    WHERE dbt_valid_to IS NULL -- most recent snapshot 

), distinct_values AS (

    SELECT DISTINCT
      -- Deal information
      deal_path,
      opportunity_deal_size,
      deal_category,
      deal_group,
      deal_size,
      calculated_deal_size,
      deal_path_engagement,
      critical_deal_flag

    FROM prep_crm_opportunity

)
SELECT 
    {{ dbt_utils.generate_surrogate_key(['deal_path', 'opportunity_deal_size', 'deal_category', 'deal_group', 'deal_size', 'calculated_deal_size', 'deal_path_engagement', 'critical_deal_flag']) }} AS dim_crm_opportunity_deal_sk,
    *
FROM distinct_values