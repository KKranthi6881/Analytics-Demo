{%- macro incremental_backfill_filter_with_buffer(filter_date, this_filter_date, buffer_days=1) -%}
{#
  This macro generates incremental backfill filtering logic with configurable date buffers.
  It adds buffer days to start/end dates to handle scenarios where timestamps may not align perfectly
  (e.g., behavior_at vs last_uploaded_at).

  Args:
      filter_date (string): The column name to filter on (e.g., 'last_uploaded_at')
      this_filter_date (string): The column name to filter against from this (e.g., 'last_uploaded_at')
      buffer_days (integer): Number of days to buffer start/end dates (default: 1)

  Variables used (both must be provided together):
      incremental_backfill_start_date (string): Explicit start date for backfill.
      incremental_backfill_end_date (string): Explicit end date for backfill.

  Example usage:
      -- With explicit dates (buffers both start and end)
      dbt run --vars '{"incremental_backfill_start_date": "2024-01-01", "incremental_backfill_end_date": "2024-01-31"}'
      -- Results in: last_uploaded_at >= '2023-12-31' AND last_uploaded_at < '2024-02-01'

      -- Without vars (only buffers start date for incremental)
      -- Results in: last_uploaded_at > (SELECT DATEADD(day, -1, MAX(last_uploaded_at)) FROM table)
#}

{%- set start_date_override = var('incremental_backfill_start_date', none) -%}
{%- set end_date_override = var('incremental_backfill_end_date', none) -%}

{% if is_incremental() %}

  {%- if start_date_override and end_date_override -%}
    {#- Explicit backfill: Apply buffer to both start and end dates -#}
    {%- set buffered_start = (modules.datetime.datetime.strptime(start_date_override, '%Y-%m-%d') - modules.datetime.timedelta(days=buffer_days)).strftime('%Y-%m-%d') -%}
    {%- set buffered_end = (modules.datetime.datetime.strptime(end_date_override, '%Y-%m-%d') + modules.datetime.timedelta(days=buffer_days)).strftime('%Y-%m-%d') -%}

    {{ filter_date }} >= '{{ buffered_start }}'
    AND {{ filter_date }} < '{{ buffered_end }}'

  {%- else -%}
    {#- Regular incremental: Buffer start date only, no end constraint -#}
    {{ filter_date }} > (SELECT DATEADD(day, -{{ buffer_days }}, MAX({{ this_filter_date }})) FROM {{ this }})
  {%- endif -%}

{% else %}
  {#- Full refresh or initial table creation -#}
  {%- if start_date_override and end_date_override -%}
    {#- Explicit backfill with buffer -#}
    {%- set buffered_start = (modules.datetime.datetime.strptime(start_date_override, '%Y-%m-%d') - modules.datetime.timedelta(days=buffer_days)).strftime('%Y-%m-%d') -%}
    {{ filter_date }} > '{{ buffered_start }}'
  {%- else -%}
    {#- Default full refresh window: last 30 days -#}
    {{ filter_date }} > DATEADD(day, -30, CURRENT_DATE())
  {%- endif -%}
{% endif %}
{% endmacro %}
