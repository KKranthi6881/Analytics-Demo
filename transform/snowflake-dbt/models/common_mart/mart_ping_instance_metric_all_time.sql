{{ config(
    tags=["product", "mnpi_exception"],
    snowflake_warehouse="lab_transforming_xl"
) }}

{{ macro_mart_ping_instance_metric('fct_ping_instance_metric_all_time') }}
