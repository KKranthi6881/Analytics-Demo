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
    -- we get yesterday's rows rather than max(dbt_updated_at)
    WHERE dbt_updated_at >= DATEADD(DAY, -1, CURRENT_DATE()) 

    {% endif %}

), 

{% if is_incremental() %}
-- on incremental runs we get the distinct rows from recently added rows in prep_crm_opportunity, 
-- then union these with the existing distinct values in the current table
    
distinct_values_recent AS (

    -- For incremental runs, only get distinct values from new/updated records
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

distinct_values_previous AS (

    -- Get existing distinct values from the target table (no need to SELECT DISTINCT because they are already distinct)
    SELECT 
      deal_path,
      opportunity_deal_size,
      deal_category,
      deal_group,
      deal_size,
      calculated_deal_size,
      deal_path_engagement
    FROM {{ this }}

), 

{% endif %}

distinct_values AS (

    {% if is_incremental() %}
    -- Combine new and existing distinct values
    SELECT * FROM distinct_values_recent

    UNION

    SELECT * FROM distinct_values_previous

    {% else %}

    -- For full refresh, get all distinct values from the full set of rows in prep+_crm_opportunity
    SELECT DISTINCT
      deal_path,
      opportunity_deal_size,
      deal_category,
      deal_group,
      deal_size,
      calculated_deal_size,
      deal_path_engagement
    FROM prep_crm_opportunity

    {% endif %}

),
unioned AS (

  SELECT 
      {{ dbt_utils.generate_surrogate_key(get_opportunity_deal_fields()) }} AS dim_crm_opportunity_deal_sk,
      *
  FROM distinct_values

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

)
SELECT *
FROM unioned