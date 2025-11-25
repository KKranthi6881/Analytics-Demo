{% macro schema_exists(database_name, schema_name) %}
    {% set query %}
{#        SELECT COUNT(1) as schema_count#}
{#        FROM {{ database_name }}.INFORMATION_SCHEMA.SCHEMATA#}
{#        WHERE SCHEMA_NAME = UPPER('{{ schema_name }}')#}
{#          AND CATALOG_NAME = UPPER('{{ database_name }}')#}
        show terse schemas like '{{ schema_name }}' in database {{ database_name }} limit 1;
    {% endset %}
{#    {{ log(query, info=true) }}#}
{#    {% set results = run_query(query) %}#}
{##}
    {% if execute %}
{#        {% set schema_count = results.columns[0].values()[0] %}#}
{#        {% if schema_count > 0 %}#}
{#            {{ return(true) }}#}
{#        {% else %}#}
{#            {{ return(false) }}#}
{#        {% endif %}#}
{#    {% else %}#}
{#        {{ return(false) }}#}
{#    {% endif %}#}

        return run_query(schema_exists_query)|length > 0
    {% else %}
        {{ return(false) }}}
    {% endif %}
{% endmacro %}