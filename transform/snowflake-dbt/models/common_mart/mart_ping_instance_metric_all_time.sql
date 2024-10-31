{{ config(
    tags=["product", "mnpi_exception"]
) }}

{% if not is_incremental() %}
  {{ config(snowflake_warehouse = generate_warehouse_name('4XL')) }}
{% endif %}

{{ macro_mart_ping_instance_metric('fct_ping_instance_metric_all_time') }}
