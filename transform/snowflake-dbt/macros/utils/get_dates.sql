{% macro get_dates() %}
{% set year_value = var('year', (run_started_at - modules.datetime.timedelta(1)).strftime('%Y')) | int %}
{% set month_value = var('month', (run_started_at - modules.datetime.timedelta(1)).strftime('%m')) | int %}
{% set start_date = modules.datetime.datetime(year_value, month_value, 1) %}
{% set end_date = (start_date + modules.datetime.timedelta(days=31)).strftime('%Y-%m-01') %}
  {% do return([start_date,end_date]) %}
{% endmacro %}

{% macro get_start_date() %}
  {{ return(get_dates()[0]) }}
{% endmacro %}

{% macro get_end_date() %}
  {{ return(get_dates()[1]) }}
{% endmacro %}