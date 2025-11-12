{%- macro get_database_name(db, is_production) -%}
{{ log("db name: " ~ db, info=True) }}
{{ log("is_production: " ~ is_production, info=True) }}

    {%- if is_production -%}
        PROD
    {%- else -%}
        {{ target.database | trim }}_PROD
    {%- endif -%}
{%- endmacro -%}