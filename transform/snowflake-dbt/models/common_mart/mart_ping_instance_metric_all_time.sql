{{ config(
    tags=["product", "mnpi_exception"],
    pre_hook='{{ set_model_warehouse(full_refresh_warehouse_size="4XL") }}',
    post_hook='{{ set_model_warehouse() }}'
) }}

{{ macro_mart_ping_instance_metric('fct_ping_instance_metric_all_time') }}
