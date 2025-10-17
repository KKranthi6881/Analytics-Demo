{% macro clean_content() %}

{%- set production_targets = production_targets() -%}
{%- set db_prep = env_var("SNOWFLAKE_PREP_DATABASE") -%}
{%- set db_prod = env_var("SNOWFLAKE_PROD_DATABASE") -%}
{%- set production_databases = [db_prep] -%}
{%- set target_schema_name = "ZENDESK_FIVETRAN_AI_PROCESSED" -%}
{%- set function_name = "CLEAN_CONTENT" -%}

{% for db in production_databases %}
    {%- if target.name in production_targets -%}

    CREATE OR REPLACE FUNCTION "{{ db | trim }}".{{target_schema_name}}.{{ function_name }}(content_text STRING)

    {%- else -%}

    CREATE OR REPLACE FUNCTION "{{ target.database | trim }}_{{ db | trim }}".{{target_schema_name}}.{{ function_name }}(content_text STRING)

    {% endif %}
    RETURNS STRING
    LANGUAGE SQL
    COMMENT = 'Cleans text content by removing PII, paths, and noise'
    AS
    $$
        TRIM(
            REGEXP_REPLACE(
                REGEXP_REPLACE(
                    REGEXP_REPLACE(
                        REGEXP_REPLACE(
                            content_text,
                            '_{5,}[^_]*_{5,}|Viele Grüße[\\s\\S]*?DE\\d+|Gesellschaft:[\\s\\S]*?USt\\.-IdNr\\. DE\\d+|Best Regards,[\\s\\S]*?GitLab Support[\\s\\S]*?doing!|main:\\s*--[^\\n]*',
                            '', 1, 0, 'si'
                        ),
                        '/opt/gitlab/embedded/service/gitlab-rails[^\\s]*|/[\\w\\-\\./]+\\.rb:\\d+',
                        '[PATH]', 1, 0, 'i'
                    ),
                    '\\b\\d{11,}\\b',
                    '[ID]', 1, 0, 'i'
                ),
                'https?://[^\\s]+|www\\.[^\\s]+|\\s+',
                ' ', 1, 0, 'i'
            )
        )
    $$;

    {%- if target.name in production_targets -%}

    GRANT USAGE ON FUNCTION "{{ db | trim }}".{{target_schema_name}}.{{ function_name }}(STRING) TO ROLE TRANSFORMER;

    {%- else -%}

    GRANT USAGE ON FUNCTION "{{ target.database | trim }}_{{ db | trim }}".{{target_schema_name}}.{{ function_name }}(STRING) TO ROLE TRANSFORMER;

    {%- endif -%}

    {% endfor %}
{% endmacro %}
