{{ config(

    materialized = "incremental",
    unique_key = "clean_event_id",
    full_refresh = false,
    incremental_strategy = "merge_sum",
    merge_sum_columns = ['"EVENT_COUNT"'],
    on_schema_change = "sync_all_columns",
    tmp_relation_type = "table",
    snowflake_warehouse=generate_warehouse_name('XS')
) }}

WITH gitlab AS (
  
  SELECT
    event_id
  FROM {{ ref('snowplow_gitlab_good_events_source') }}
  WHERE derived_tstamp > '2025-01-13'
    --AND derived_tstamp < '2025-01-14'
  {% if is_incremental() %}
    AND derived_tstamp > (SELECT MAX(last_checked)::DATE::VARCHAR FROM {{ this }})
  {% endif %}

),

counts AS (
  
  SELECT
    IFF(REGEXP_LIKE(event_id, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'), event_id, NULL) AS clean_event_id
    COUNT(*) AS event_count,
    CURRENT_TIMESTAMP AS last_checked
  FROM gitlab
  GROUP BY 1

)
    
SELECT *
FROM counts
ORDER BY clean_event_id
