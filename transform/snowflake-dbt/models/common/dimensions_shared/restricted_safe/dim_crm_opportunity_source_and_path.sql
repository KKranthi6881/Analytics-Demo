{{ config(
    tags=["six_hourly"],
    materialized="incremental",
    unique_key="dim_crm_opportunity_source_and_path_sk",
    on_schema_change="sync_all_columns",
    incremental_strategy="merge"
) }}

WITH prep_crm_opportunity AS (
    SELECT *
    FROM {{ref('prep_crm_opportunity')}}
    {% if is_incremental() %}

    WHERE dbt_updated_at >= DATEADD('day', -1, CURRENT_TIMESTAMP)

    {% endif %}
),

distinct_values AS (
    SELECT DISTINCT
      -- Source & Path information
      primary_campaign_source_id,
      generated_source,
      lead_source,
      net_new_source_categories,
      sales_qualified_source,
      sales_qualified_source_grouped,
      sales_path,
      subscription_type,
      source_buckets,
      opportunity_development_representative,
      sdr_or_bdr,
      iqm_submitted_by_role,
      sdr_pipeline_contribution
    FROM prep_crm_opportunity
),

{% if is_incremental() %}
-- Only include records that don't already exist in the target on incremental runs
distinct_values_with_key AS (
    SELECT 
        {{ dbt_utils.generate_surrogate_key(get_opportunity_source_and_path_fields()) }} AS dim_crm_opportunity_source_and_path_sk,
        *
    FROM distinct_values
    WHERE dim_crm_opportunity_source_and_path_sk NOT IN (
        SELECT dim_crm_opportunity_source_and_path_sk FROM {{ this }})
),
{% else %}
distinct_values_with_key AS (
    SELECT 
        {{ dbt_utils.generate_surrogate_key(get_opportunity_source_and_path_fields()) }} AS dim_crm_opportunity_source_and_path_sk,
        *
    FROM distinct_values
),
{% endif %}

final AS (

-- Final output
SELECT * FROM distinct_values_with_key

{% if not is_incremental() %}
UNION ALL

-- Missing member info (only included in full refresh)
SELECT
    MD5('-1')                                          AS dim_crm_opportunity_source_and_path_sk,
    'Missing primary_campaign_source_id'                AS primary_campaign_source_id,
    'Missing generated_source'                          AS generated_source,
    'Missing lead_source'                               AS lead_source,
    'Missing net_new_source_categories'                 AS net_new_source_categories,
    'Missing sales_qualified_source'                    AS sales_qualified_source,
    'Missing sales_qualified_source_grouped'            AS sales_qualified_source_grouped,
    'Missing sales_path'                                AS sales_path,
    'Missing subscription_type'                         AS subscription_type,
    'Missing source_buckets'                            AS source_buckets,
    'Missing opportunity_development_representative'    AS opportunity_development_representative,
    'Missing sdr_or_bdr'                                AS sdr_or_bdr,
    'Missing iqm_submitted_by_role'                     AS iqm_submitted_by_role,
    0                                                   AS sdr_pipeline_contribution
{% endif %}

)
SELECT *
FROM final