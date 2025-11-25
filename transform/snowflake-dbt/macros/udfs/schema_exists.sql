{% macro schema_exists(database_name, schema_name) %}
    {% set query %}
        SHOW TERSE SCHEMAS LIKE '{{ schema_name }}' in DATABASE "{{ database_name }}" LIMIT 1;
    {% endset %}
    {{ log(query, info=true) }}

    {% if execute %}
        {% set results = run_query(query) %}
        {% if results and results.rows | length > 0 %}
            {{ return(true) }}
        {% else %}
            {{ return(false) }}
        {% endif %}
    {% else %}
        {{ return(false) }}
    {% endif %}
{% endmacro %}