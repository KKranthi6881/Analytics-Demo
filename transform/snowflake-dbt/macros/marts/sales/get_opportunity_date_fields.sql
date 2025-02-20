{% macro get_date_fields_for_opportunities(date_mappings) %}
    SELECT
        -- Field selections
        crm_opportunity_snapshot_id,
        {% for mapping in date_mappings %}
            {% if mapping is string %}
                {# Handle simple string case - use default naming #}
                {% set date_column = mapping %}
                {% set date_alias = date_column | replace('_id', '') %}
                {% set field_prefix = date_alias | replace('_date', '') %}
                {% set join_alias = date_alias %}
            {% else %}
                {# Handle tuple case with custom alias #}
                {% set date_column = mapping[0] %}
                {% set date_alias = mapping[1] + '_date' %}  {# Create unique join alias using the custom prefix #}
                {% set field_prefix = mapping[1] %}
                {% set join_alias = date_alias %}
            {% endif %}
            
        {{ join_alias }}.date_actual                               AS {{ field_prefix }}_date,
        {{ join_alias }}.first_day_of_month                        AS {{ field_prefix }}_month,
        {{ join_alias }}.first_day_of_fiscal_quarter               AS {{ field_prefix }}_fiscal_quarter_date,
        {{ join_alias }}.fiscal_quarter_name_fy                    AS {{ field_prefix }}_fiscal_quarter_name,
        {{ join_alias }}.fiscal_year                               AS {{ field_prefix }}_fiscal_year
            {%- if not loop.last %},{% endif %}
        {% endfor %}

    FROM {{ ref('fct_crm_opportunity', v=2) }}
        {% for mapping in date_mappings %}
            {% if mapping is string %}
                {% set date_column = mapping %}
                {% set join_alias = date_column | replace('_id', '') %}
            {% else %}
                {% set date_column = mapping[0] %}
                {% set join_alias = mapping[1] + '_date' %}  {# Use same unique join alias as in SELECT #}
            {% endif %}
        LEFT JOIN {{ ref('dim_date') }} AS {{ join_alias }}
            ON {{ ref('fct_crm_opportunity', v=2) }}.{{ date_column }} = {{ join_alias }}.date_id
        {% endfor %}

{%- endmacro %}