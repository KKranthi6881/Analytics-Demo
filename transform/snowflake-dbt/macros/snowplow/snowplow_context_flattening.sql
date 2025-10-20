{% macro snowplow_context_flattening() %}

{#
  Extracts Snowplow context fields by querying the snowplow_gitlab_context_columns model at compile time.
  This approach generates the context extraction SQL during compilation, which is then used at runtime.

  The macro queries the snowplow_gitlab_context_columns model to discover all context schemas and fields,
  then generates the appropriate SQL for context extraction and field aliasing.

  This works in conjunction with a schema_fields CTE in the calling model for optimal performance.
#}

  {%- if execute -%}
    {# Query the snowplow_gitlab_context_columns model directly at compile time #}
    {%- set schema_field_query -%}
      SELECT
        schema_name,
        -- Remove version from schema URL and add wildcard for schema evolution compatibility
        REGEXP_REPLACE(discovery_schema_url, '/[0-9]+-[0-9]+-[0-9]+$', '/%') AS schema_url,
        ARRAY_AGG(
          OBJECT_CONSTRUCT(
            'field', column_name,
            'alias', field_name,
            'is_extra', CASE WHEN cleaned_column_path LIKE 'extra_%' THEN TRUE ELSE FALSE END,
            -- Map Snowflake data types to appropriate SQL types
            'data_type', CASE 
              WHEN column_data_type = 'INTEGER' THEN 'INT'
              WHEN column_data_type = 'BOOLEAN' THEN 'BOOLEAN'
              WHEN column_data_type = 'VARIANT' THEN 'VARIANT'
              WHEN column_data_type = 'TIMESTAMP' THEN 'TIMESTAMP'
              WHEN column_data_type != 'VARCHAR' THEN column_data_type
              ELSE 'VARCHAR'
            END,
            -- Special handling for complex fields
            'formula', CASE
              WHEN column_name = 'options_count' AND schema_name = 'code_suggestions_context'
                THEN 'NULLIF(code_suggestions_context[''options_count'']::VARCHAR, ''null'')'
              ELSE NULL
            END
          )
        ) AS field_list
      FROM {{ ref('snowplow_gitlab_context_columns') }}
      GROUP BY schema_name, schema_url
      ORDER BY schema_name
    {%- endset -%}
    
    {%- set results = run_query(schema_field_query) -%}
    
    {# Generate context extraction for all schemas #}
    {%- for row in results -%}
      {%- set schema_name = row[0] -%}
      {%- set schema_url = row[1] -%}
      {%- set field_list = fromjson(row[2]) -%}

      -- {{ schema_name | title | replace('_', ' ') }} Context
      FILTER(contexts['data'], val -> val['schema']::VARCHAR LIKE '{{ schema_url }}')[0]['data']            AS {{ schema_name }}_context,
      FILTER(contexts['data'], val -> val['schema']::VARCHAR LIKE '{{ schema_url }}')[0]['schema']::VARCHAR AS {{ schema_name }}_context_schema,
      IFF({{ schema_name }}_context IS NOT NULL, TRUE, FALSE)::BOOLEAN                                      AS has_{{ schema_name }}_context,
      {% for field_obj in field_list %}
        {%- set field = field_obj.get('field') -%}
        {%- set alias = field_obj.get('alias', field) -%}
        {%- set is_extra = field_obj.get('is_extra', false) -%}
        {%- set data_type = field_obj.get('data_type', 'VARCHAR') | upper -%}
        {%- set custom_formula = field_obj.get('formula') -%}

        {%- if custom_formula -%}
          {%- set formula = custom_formula -%}
        {%- elif is_extra -%}
          {%- set formula = schema_name + "_context['extra']['" + field + "']" -%}
        {%- elif schema_name == 'performance_timing' and data_type == 'TIMESTAMP' -%}
        {# Special handling for performance_timing context timestamp fields - convert milliseconds to seconds 
        NULLs if 0 or 1
        #}
          {%- set formula = "IFF(" + schema_name + "_context['" + field + "']::NUMBER < 2, NULL, (" + schema_name + "_context['" + field + "']::NUMBER / 1000))" -%}
        {%- else -%}
          {%- set formula = schema_name + "_context['" + field + "']" -%}
        {%- endif -%}

      {{ formula }}::{{ data_type }} AS {{ alias }}{%- if not loop.last %},
      {% endif %}
      {%- endfor -%}
      
      {%- if not loop.last %},
      {% endif %}
    {%- endfor -%}
  {%- else -%}
    -- Dynamic context columns will be generated at runtime from snowplow_gitlab_context_columns model
  {%- endif -%}
{% endmacro %}