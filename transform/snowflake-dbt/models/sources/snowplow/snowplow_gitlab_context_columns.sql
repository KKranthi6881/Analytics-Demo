{{ config({
    "materialized":"incremental",
    "unique_key": "field_name",
    "merge_exclude_columns": ["discovery_event_id", "discovery_at", "discovery_schema_version", "discovery_schema_url", "column_data_type"],
    "on_schema_change":"sync_all_columns",
    "tmp_relation_type":"table",
    "full_refresh": only_force_full_refresh(),
    "snowflake_warehouse": generate_warehouse_name('XL')
  })
}}

WITH event_source AS (
  SELECT
    event_id,
    contexts,
    uploaded_at
  FROM {{ ref('snowplow_gitlab_good_events_source') }}  -- Sample to maintain performance.
  {% if is_incremental() %}
  SAMPLE (0.1) --(1000000 ROWS)
  {% else %}
  LIMIT 0
  {% endif %}
),

baseline AS (
  SELECT *
  FROM {{ ref('snowplow_gitlab_context_columns_baseline') }}
  {% if is_incremental() %}
    LIMIT 0
  {% endif %}
),

exclusions AS (
  SELECT *
  FROM {{ ref('snowplow_gitlab_context_field_exclusions') }}
),

filtered_source AS (

  SELECT
    event_id,
    uploaded_at                                   AS discovery_at,
    -- Parse JSON once and filter contexts early
    FILTER(
      TRY_PARSE_JSON(contexts)['data'],
      val -> val['schema']::VARCHAR LIKE 'iglu:com.gitlab/%'
      OR val['schema']::VARCHAR LIKE 'iglu:org.w3/%'
      OR val['schema']::VARCHAR LIKE 'iglu:com.snowplowanalytics.snowplow/%'
    )                                             AS filtered_contexts,
    REDUCE(
      ARRAY_SORT(filtered_contexts), [], (acc, val) ->
      ARRAY_APPEND(
        acc,
        OBJECT_CONSTRUCT(
          val['schema']::VARCHAR,
          ARRAY_SORT(
            ARRAY_CAT(
              OBJECT_KEYS(val['data']),
              COALESCE(OBJECT_KEYS(val['data']['extra']), [])
            )
          )
        )
      )
    )                                             AS context_field_list,
    MD5(ARRAY_TO_STRING(context_field_list, ',')) AS fields_key

  FROM event_source
  WHERE contexts IS NOT NULL
    -- Pre-filter to reduce data volume
    AND ARRAY_SIZE(filtered_contexts) > 0
    {% if is_incremental() %}
      AND uploaded_at > (SELECT MAX(discovery_at) FROM {{ this }})
    {% endif %}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY fields_key ORDER BY uploaded_at DESC) = 1

),

base_flatten AS (

  SELECT
    filtered_source.event_id,
    filtered_source.discovery_at,
    contexts.seq                                                 AS json_sequence,
    contexts.key                                                 AS json_key,
    contexts.path                                                AS json_path,
    contexts.value                                               AS json_value,
    -- Extract array index for contexts
    REGEXP_SUBSTR(contexts.path, '\\[([0-9]+)\\]', 1, 1, 'e', 1) AS context_index
  FROM filtered_source
  INNER JOIN LATERAL FLATTEN(input => filtered_source.filtered_contexts, recursive => TRUE) AS contexts
  WHERE contexts.key IS NOT NULL
),

schema_mapping AS (
  SELECT
    json_sequence,
    context_index,
    CASE
      WHEN json_value::VARCHAR LIKE '%com.gitlab/gitlab_standard/%' THEN 'gitlab_standard'
      WHEN json_value::VARCHAR LIKE '%com.gitlab/gitlab_service_ping/%' THEN 'gitlab_service_ping'
      WHEN json_value::VARCHAR LIKE '%com.gitlab/gitlab_experiment/%' THEN 'gitlab_experiment'
      WHEN json_value::VARCHAR LIKE '%com.gitlab/code_suggestions_context/%' THEN 'code_suggestions'
      WHEN json_value::VARCHAR LIKE '%com.gitlab/ide_extension_version/%' THEN 'ide_extension_version'
      WHEN json_value::VARCHAR LIKE '%org.w3/PerformanceTiming/%' THEN 'performance_timing'
      WHEN json_value::VARCHAR LIKE '%com.snowplowanalytics.snowplow/web_page/%' THEN 'web_page'
      WHEN json_value::VARCHAR LIKE '%com.gitlab/ai_context/%' THEN 'ai_context'
      WHEN json_value::VARCHAR LIKE '%com.gitlab/billable_usage/%' THEN 'billable_usage'
    END                                                                                   AS context_name,
    -- Add schema version extraction
    REGEXP_SUBSTR(json_value::VARCHAR, 'jsonschema/([0-9]+-[0-9]+-[0-9]+)', 1, 1, 'e', 1) AS schema_version,
    json_value::VARCHAR                                                                   AS full_schema_url
  FROM base_flatten
  WHERE json_key = 'schema' -- Take the base & flatenned schema records
    AND context_index IS NOT NULL -- Ignore the base schema record
    AND context_name IS NOT NULL  -- Filter out non-matching schemas immediately
),

field_data AS (
  SELECT
    event_id,
    discovery_at,
    json_sequence,
    context_index,
    json_key,
    json_path,
    json_value
  FROM base_flatten
  WHERE json_key != 'schema'
    AND json_key IS NOT NULL
    -- Exclude purely numeric keys (like '1', '10', '11', '12')
    AND NOT REGEXP_LIKE(json_key, '^[0-9]+$')
    AND NOT CONTAINS(json_value, '{') -- Exclude objects
    AND NOT CONTAINS(json_value, '[')  -- Exclude arrays
),

joined AS (
  SELECT
  -- the event that first discovered this field
    field_data.event_id            AS discovery_event_id,
    -- when this field was first seen
    -- For incremental logic
    field_data.discovery_at,
    schema_mapping.context_name    AS schema_name,
    schema_mapping.schema_version  AS discovery_schema_version,
    schema_mapping.full_schema_url AS discovery_schema_url,
    field_data.json_key            AS column_name,
    CASE
      WHEN schema_name = 'performance_timing' THEN 'TIMESTAMP' -- All fields in performance_timing are unix timestamps
      WHEN REGEXP_LIKE(field_data.json_value, '[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}.*') THEN 'TIMESTAMP'
      ELSE TYPEOF(field_data.json_value)
    END                            AS column_data_type,
    REGEXP_REPLACE(
      REGEXP_REPLACE(
        REGEXP_REPLACE(field_data.json_path, '^\\[[0-9]+\\]\\.data\\.', ''),  -- Remove [0].data.
        '\\[[0-9]+\\]', ''                                         -- Remove all [0], [1], etc.
      ),
      '\\.', '_'                                                   -- Replace dots with underscores
    )                              AS cleaned_column_path,
    -- Convert camelCase to snake_case
    schema_mapping.context_name || '_' || 
    LOWER(
      REGEXP_REPLACE(cleaned_column_path, '([A-Z])', '_\\1', 2)
    )                              AS field_name
  FROM field_data
  INNER JOIN schema_mapping
    ON field_data.json_sequence = schema_mapping.json_sequence
      AND field_data.context_index = schema_mapping.context_index
  WHERE schema_mapping.context_name IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY field_name ORDER BY field_data.discovery_at DESC) = 1
),

-- Exclude unwanted fields
final AS (
  SELECT joined.*
  FROM joined
  LEFT JOIN exclusions
    ON joined.schema_name = exclusions.schema_name
      AND joined.column_name = exclusions.column_name
  WHERE exclusions.schema_name IS NULL
    AND exclusions.column_name IS NULL
),

union_baseline AS (
  SELECT * FROM final
  UNION ALL
  SELECT * FROM baseline
)

SELECT *
FROM union_baseline
