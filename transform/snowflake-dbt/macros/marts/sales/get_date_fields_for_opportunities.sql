{% macro get_date_fields_for_opportunities(date_columns) %}
    -- Field selections
    crm_opportunity_snapshot_id,
    {% for date_column in date_columns %}
        {% set date_alias = date_column | replace('_id', '') %}
        {% set field_prefix = date_alias | replace('_date', '') %}
    {{ date_alias }}.date_actual                                AS {{ field_prefix }}_date,
    {{ date_alias }}.first_day_of_month                        AS {{ field_prefix }}_month,
    {{ date_alias }}.first_day_of_fiscal_quarter               AS {{ field_prefix }}_fiscal_quarter_date,
    {{ date_alias }}.fiscal_quarter_name_fy                    AS {{ field_prefix }}_fiscal_quarter_name,
    {{ date_alias }}.fiscal_year                               AS {{ field_prefix }}_fiscal_year
        {%- if not loop.last %},{% endif %}
    {% endfor %}

FROM {{ ref('fct_crm_opportunity', v=2) }}
    {% for date_column in date_columns %}
        {% set date_alias = date_column | replace('_id', '') %}
    LEFT JOIN {{ ref('dim_date') }} AS {{ date_alias }}
        ON {{ ref('fct_crm_opportunity', v=2) }}.{{ date_column }} = {{ date_alias }}.date_id
    {% endfor %}

{%- endmacro %}