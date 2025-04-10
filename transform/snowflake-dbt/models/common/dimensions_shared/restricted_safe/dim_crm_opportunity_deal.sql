{{ config(
    tags=["six_hourly"],
    materialized="incremental",
    unique_key="dim_crm_opportunity_deal_sk",
    on_schema_change="sync_all_columns"
) }}

WITH prep_crm_opportunity AS (

    SELECT *
    FROM {{ref('prep_crm_opportunity')}}

    {% if is_incremental() %}
    -- On incremental runs, only process records updated in the last 10 hours
    WHERE dbt_updated_at >= DATEADD('hour', -10, CURRENT_TIMESTAMP)
    {% endif %}

),

{% if is_incremental() %}
-- On incremental runs, get existing records from the target table
existing_records AS (
    SELECT *
    FROM {{ this }}
),
{% endif %}

distinct_values AS (

  SELECT DISTINCT
    deal_path,
    opportunity_deal_size,
    deal_category,
    deal_group,
    deal_size,
    calculated_deal_size,
    deal_path_engagement

  FROM prep_crm_opportunity

),

distinct_values_with_sk AS (
    SELECT
      {{ dbt_utils.generate_surrogate_key(get_opportunity_deal_fields()) }} AS dim_crm_opportunity_deal_sk,
      *
    FROM distinct_values
),

final AS (
    {% if is_incremental() %}
    -- For incremental approach: get existing records not affected by this update
    SELECT * 
    FROM existing_records
    WHERE dim_crm_opportunity_deal_sk NOT IN (SELECT dim_crm_opportunity_deal_sk FROM distinct_values_with_sk)
    
    UNION ALL
    
    -- Add new distinct combinations
    SELECT * 
    FROM distinct_values_with_sk
    {% else %}
    -- For full refresh: use all distinct values plus add a missing member
    SELECT * 
    FROM distinct_values_with_sk
    
    UNION ALL
    
    -- Missing member info
    SELECT
      MD5('-1')                                                                 AS dim_crm_opportunity_deal_sk,
      'Missing deal_path'                                                       AS deal_path,
      'Missing opportunity_deal_size'                                           AS opportunity_deal_size,
      'Missing deal_category'                                                   AS deal_category,
      'Missing deal_group'                                                      AS deal_group,
      'Missing deal_size'                                                       AS deal_size,
      'Missing calculated_deal_size'                                            AS calculated_deal_size,
      'Missing deal_path_engagement'                                            AS deal_path_engagement
    {% endif %}
)

SELECT *
FROM final