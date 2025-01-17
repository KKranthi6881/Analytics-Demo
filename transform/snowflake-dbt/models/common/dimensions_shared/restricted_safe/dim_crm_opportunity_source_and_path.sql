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
      {{ dbt_utils.generate_surrogate_key(['primary_campaign_source_id','generated_source', 'lead_source', 'net_new_source_categories', 'sales_qualified_source', 'sales_qualified_source_grouped', 'sales_path', 'sales_type', 'subscription_type', 'source_buckets', 'opportunity_development_representative', 'sdr_or_bdr', 'iqm_submitted_by_role', 'sdr_pipeline_contribution']) }} AS dim_crm_opportunity_source_and_path_sk,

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

    FROM sfdc_opportunity

)
SELECT *
FROM final