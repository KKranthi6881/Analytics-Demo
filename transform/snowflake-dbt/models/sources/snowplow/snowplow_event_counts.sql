{{ config(

    materialized = "incremental",
    unique_key = "clean_event_id",
    full_refresh = only_force_full_refresh(),
    incremental_strategy = "merge_sum",
    merge_sum_columns = ['"EVENT_COUNT"'],
    on_schema_change = "sync_all_columns",
    tmp_relation_type = "table",
    cluster_by = ["clean_event_id"],
    automatic_clustering = true,
    snowflake_warehouse=generate_warehouse_name('XL')
) }}

WITH gitlab AS (
  
  SELECT
    IFF(REGEXP_LIKE(event_id, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'), event_id, NULL) AS clean_event_id,
  FROM {{ ref('snowplow_gitlab_good_events_source') }}
  WHERE clean_event_id IS NOT NULL
  AND derived_tstamp =< CURRENT_TIMESTAMP::VARCHAR
  {% if is_incremental() %}
    AND derived_tstamp > (SELECT MAX(last_checked)::VARCHAR FROM {{ this }})
  {% endif %}

),

counts AS (
  
  SELECT
    clean_event_id,
    COUNT(*) AS event_count,
    CURRENT_TIMESTAMP AS last_checked
  FROM gitlab
  GROUP BY 1

)
    
SELECT *
FROM counts
