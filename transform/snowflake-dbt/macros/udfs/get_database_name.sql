{%- macro get_database_name(db, is_production) -%}
    {%- if is_production -%}
        {{ db | trim }}
    {%- else -%}
        "{{ target.database | trim }}_{{ db | trim }}"
    {%- endif -%}
{%- endmacro -%}