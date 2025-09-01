{% macro generate_trial_order_id(column_name) %}
    ({{ column_name }} + 10000000)::NUMBER
{% endmacro %}
