{{ config(
    tags=["six_hourly"]
) }}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity',v=2)}}
    WHERE dbt_valid_to IS NULL -- most recent snapshot 

), distinct_values AS (

    SELECT DISTINCT
      -- Source & Path information
      primary_campaign_source_id,
      generated_source,
      lead_source,
      net_new_source_categories,
      sales_qualified_source,
      sales_qualified_source_grouped,
      sales_path,
      sales_type,
      subscription_type,
      source_buckets,
      opportunity_development_representative,
      sdr_or_bdr,
      iqm_submitted_by_role,
      sdr_pipeline_contribution

    FROM prep_crm_opportunity

)
SELECT 
  {{ dbt_utils.generate_surrogate_key(['primary_campaign_source_id','generated_source', 'lead_source', 'net_new_source_categories', 'sales_qualified_source', 'sales_qualified_source_grouped', 'sales_path', 'sales_type', 'subscription_type', 'source_buckets', 'opportunity_development_representative', 'sdr_or_bdr', 'iqm_submitted_by_role', 'sdr_pipeline_contribution']) }} AS dim_crm_opportunity_source_and_path_sk,
  *
FROM distinct_values