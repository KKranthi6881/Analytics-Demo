{%- macro incremental_backfill_filter(filter_date, this_filter_date, date_part='month') -%}
  {#
    This macro generates incremental backfill filtering logic based on configurable date variables.
    It handles both incremental runs and full refresh scenarios with flexible backfill windows.
    
    Args:
        filter_date (string): The column name to filter on (e.g., 'behavior_at', 'created_at')
        this_filter_date (string): The column name to filter against from this (e.g., 'behavior_at', 'created_at')
        date_part (string): The date part to add for the end condition (default: 'month')
    
    Variables used:
        incremental_backfill_start_date (string): Optional override for backfill start date.
                                                If set, uses this instead of MAX calculation.
        incremental_backfill_end_date (string): Optional override for backfill end date.
                                              If set, uses this instead of calculated end date.
    
    Returns:
        String: SQL WHERE clause conditions for incremental filtering
    
    Example usage:
        WHERE {{ incremental_backfill_filter('created_at', 'updated_at') }}
        WHERE {{ incremental_backfill_filter('behavior_at', 'behavior_at', 'day') }}
  #}
  
  {%- set start_date_override = var('incremental_backfill_start_date', none) -%}
  {%- set end_date_override = var('incremental_backfill_end_date', none) -%}
  
  {% if is_incremental() %}
    {%- if start_date_override -%}
      {%- set start_condition -%}
        {{ filter_date }} > '{{ start_date_override }}'
      {%- endset -%}
    {%- else -%}
      {%- set start_condition -%}
        {{ filter_date }} > (SELECT MAX({{ this_filter_date }}) FROM {{ this }})
      {%- endset -%}
    {%- endif -%}
    
    {%- if end_date_override -%}
      {%- set end_condition -%}
        {{ filter_date }} <= '{{ end_date_override }}'
      {%- endset -%}
    {%- else -%}
      {%- set end_condition -%}
        {{ filter_date }} <= (SELECT DATEADD('{{ date_part }}', 1, MAX({{ this_filter_date }})) FROM {{ this }})
      {%- endset -%}
    {%- endif -%}
    
    AND {{ start_condition }}
    AND {{ end_condition }}
  {% else %}
    {#- Full refresh or initial table creation -#}
    {%- if start_date_override -%}
    AND {{ filter_date }} > '{{ start_date_override }}'
    {%- else -%}
    AND {{ filter_date }} > DATEADD('{{ date_part }}', -1, CURRENT_DATE())
    {%- endif -%}
  {% endif %}
{% endmacro %}