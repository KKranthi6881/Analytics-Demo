{{ config(
    materialized='incremental',
    post_hook=["{{ rolling_window_delete('behaviour_at','day', 8) }}"],
    on_schema_change = "sync_all_columns",
    tags=["product", "mnpi_exception"],
    full_refresh = only_force_full_refresh()
) }}


{{ dbt_audit(
    cte_ref="joined",
    created_by="@mdrussell",
    updated_by="@mdrussell",
    created_date="2022-12-21",
    updated_date="2024-09-18"
) }}