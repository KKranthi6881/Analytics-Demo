{%- macro incremental_backfill_filter(filter_date, this_filter_date, date_part='month', buffer_duration=0, buffer_date_part='day') -%}
  {#
    This macro generates incremental backfill filtering logic based on configurable date variables.
    It handles both incremental runs and full refresh scenarios with flexible backfill windows.
    
    Args:
        filter_date (string): The column name to filter on (e.g., 'behavior_at', 'created_at')
        this_filter_date (string): The column name to filter against from this (e.g., 'behavior_at', 'created_at')
        date_part (string): The date part to add for the end condition (default: 'month')
        buffer_duration (int): The duration of the buffer to subtract from filter dates (default: 0)
        buffer_date_part (string): The date part for the buffer duration (default: 'day')
    
    Variables used (in order of precedence):
        incremental_backfill_start_date (string): Explicit override for backfill start date.
                                                If set, uses this instead of derived or MAX calculation.
        incremental_backfill_end_date (string): Explicit override for backfill end date.
                                              If set, uses this instead of derived or calculated end date.
        incremental_backfill_date (string): Base date for deriving start/end dates when explicit dates aren't provided.
                                          Uses this as start_date and calculates end_date as one month later.
    
    Returns:
        String: SQL WHERE clause conditions for incremental filtering
    
    Example usage:
        -- Basic usage with default behavior
        WHERE {{ incremental_backfill_filter('created_at', 'updated_at') }}
        
        -- Using buffer to include 3 days of overlap
        WHERE {{ incremental_backfill_filter('created_at', 'updated_at', buffer_duration=3, buffer_date_part='day') }}
        
        -- Using explicit start and end dates
        dbt run --vars '{"incremental_backfill_start_date": "2024-01-01", "incremental_backfill_end_date": "2024-01-31"}'
        
        -- Using base date (automatically creates one-month window)
        dbt run --vars '{"incremental_backfill_date": "2024-02-01"}'
        -- Results in: behavior_at >= '2024-02-01' AND behavior_at < '2024-03-01'
        
        -- Using only start date (end date calculated from existing data)
        dbt run --vars '{"incremental_backfill_start_date": "2024-01-01"}'
        -- Results in: behavior_at >= '2024-01-01' AND behavior_at <= (SELECT DATEADD('month', 1, MAX(behavior_at)) FROM table)
  #}
  
  {%- set base_backfill_date = var('incremental_backfill_date', none)  -%}
  {%- set start_date_override = var('incremental_backfill_start_date', none) -%}
  {%- set end_date_override = var('incremental_backfill_end_date', none) -%}

  {#- Backwards compatibly for legacy implementation of incremental_backfill_date var -#}
  {%- if base_backfill_date -%}
    {%- set base_backfill_date = base_backfill_date | string | replace("'", "") -%}
  {%- endif -%}
  
  {#- Derive start_date_override from incremental_backfill_date if not explicitly provided -#}
  {%- if not start_date_override and base_backfill_date -%}
    {%- set start_date_override = base_backfill_date -%}
  {%- endif -%}
  
  {#- Derive end_date_override from incremental_backfill_date if not explicitly provided -#}
  {%- if not end_date_override and base_backfill_date -%}
    {%- set end_date_override = (modules.datetime.datetime.strptime(base_backfill_date, '%Y-%m-%d') + modules.datetime.timedelta(days=32)).replace(day=1)  -%}
    {%- set end_date_override = end_date_override.strftime('%Y-%m-%d') -%}
  {%- endif -%}
  
  {% if is_incremental() %}
    {%- if start_date_override -%}
      {%- if buffer_duration > 0 -%}
        {%- set start_condition -%}
          {{ filter_date }} >= DATEADD('{{ buffer_date_part }}', -{{ buffer_duration }}, '{{ start_date_override }}')
        {%- endset -%}
      {%- else -%}
        {%- set start_condition -%}
          {{ filter_date }} >= '{{ start_date_override }}'
        {%- endset -%}
      {%- endif -%}
    {%- else -%}
      {%- if buffer_duration > 0 -%}
        {%- set start_condition -%}
          {{ filter_date }} > (SELECT DATEADD('{{ buffer_date_part }}', -{{ buffer_duration }}, MAX({{ this_filter_date }})) FROM {{ this }})
        {%- endset -%}
      {%- else -%}
        {%- set start_condition -%}
          {{ filter_date }} > (SELECT MAX({{ this_filter_date }}) FROM {{ this }})
        {%- endset -%}
      {%- endif -%}
    {%- endif -%}
    
    {%- if end_date_override -%}
      {%- if buffer_duration > 0 -%}
        {%- set end_condition -%}
          {{ filter_date }} < DATEADD('{{ buffer_date_part }}', {{ buffer_duration }}, '{{ end_date_override }}')
        {%- endset -%}
      {%- else -%}
        {%- set end_condition -%}
          {{ filter_date }} < '{{ end_date_override }}'
        {%- endset -%}
      {%- endif -%}
    {%- else -%}
      {%- if buffer_duration > 0 -%}
        {%- set end_condition -%}
          {{ filter_date }} <= (SELECT DATEADD('{{ buffer_date_part }}', {{ buffer_duration }}, DATEADD( '{{ date_part }}', 1, MAX({{ this_filter_date }}))) FROM {{ this }})
        {%- endset -%}
      {%- else -%}
        {%- set end_condition -%}
          {{ filter_date }} <= (SELECT DATEADD('{{ date_part }}', 1, MAX({{ this_filter_date }})) FROM {{ this }})
        {%- endset -%}
      {%- endif -%}
    {%- endif -%}
    
    {{ start_condition }}
    AND {{ end_condition }}
  {% else %}
    {#- Full refresh or initial table creation - buffer not applied here -#}
    {%- if start_date_override -%}
    {{ filter_date }} > '{{ start_date_override }}'
    {%- else -%}
    {{ filter_date }} > DATEADD('{{ date_part }}', -1, CURRENT_DATE())
    {%- endif -%}
  {% endif %}
{% endmacro %}