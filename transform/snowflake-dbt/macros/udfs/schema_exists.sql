{% macro schema_exists(database_name, schema_name) %}
    {% set query %}
        SHOW TERSE SCHEMAS LIKE '{{ schema_name }}' in DATABASE {{ database_name }} LIMIT 1;
    {% endset %}

    {% if execute %}
        return run_query(query)|length > 0
    {% else %}
        return(false)
    {% endif %}
{% endmacro %}