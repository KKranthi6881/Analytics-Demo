{{ config(
    materialized='incremental',
    post_hook=["{{ rolling_window_delete('behaviour_at','day', 29) }}"],
    on_schema_change = "sync_all_columns",
    tags=["product", "mnpi_exception"],
    full_refresh = only_force_full_refresh()
) }}


SELECT ultimate_parent_namespace_id
     , gsc_pseudonymized_user_id
     , behavior_at
     , metrics_path
     , redis_event_name
FROM {{ ref('bdg_metrics_redis_events') }}
WHERE 1=1

   {% if is_incremental() %}

    AND behavior_at > (SELECT MAX(behavior_at) FROM {{this}})

   {% endif %}

AND time_frame     = '28d'
AND metrics_status = 'active'
AND data_source   IN ('internal_events', 'redis', 'redis_hll')

{{ dbt_audit(
    cte_ref="joined",
    created_by="@rbacovic",
    updated_by="@rbacovic",
    created_date="2024-1014",
    updated_date="2024-1014"
) }}