{{ config(
    materialized='incremental',
    post_hook=["{{ rolling_window_delete('behaviour_at','day', 29) }}"],
    on_schema_change = "sync_all_columns",
    tags=["product", "mnpi_exception"],
    full_refresh = only_force_full_refresh()
) }}
