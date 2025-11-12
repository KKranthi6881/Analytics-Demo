{%- macro get_database_name(db, is_production) -%}

    {%- if is_production -%}
        {{  PROD | trim }}
    {%- else -%}
        {{ target.database | trim }}_PROD
    {%- endif -%}
{%- endmacro -%}