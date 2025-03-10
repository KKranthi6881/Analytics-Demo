{{ config(

    materialized='incremental',
    unique_key='behavior_structured_event_pk',
    tags=['mnpi_exception','product'],
    on_schema_change='sync_all_columns',
    snowflake_warehouse=generate_warehouse_name('XL')
  )

}}


{{ simple_cte([
    ('fct_behavior_structured_event_code_suggestion', 'fct_behavior_structured_event_code_suggestion'),
    ('dim_behavior_event', 'dim_behavior_event'),
    ('prep_crm_account', 'prep_crm_account'),
    ('prep_crm_account_daily_snapshot', 'prep_crm_account_daily_snapshot'),
]) }}

{% if is_incremental() %} 
account_history AS (
    SELECT 
      dim_crm_account_id,
      dim_parent_crm_account_id,
      crm_account_name,
      parent_crm_account_name,
      snapshot_date,
      LAG(crm_account_name, 1, crm_account_name) 
        OVER (PARTITION BY dim_crm_account_id ORDER BY snapshot_date) AS previous_name,
      LAG(parent_crm_account_name, 1, parent_crm_account_name) 
        OVER (PARTITION BY dim_crm_account_id ORDER BY snapshot_date) AS previous_parent_name,
      CONDITIONAL_TRUE_EVENT(crm_account_name != previous_name)
        OVER (PARTITION BY dim_crm_account_id ORDER BY snapshot_date) AS name_change_group,
      CONDITIONAL_TRUE_EVENT(COALESCE(parent_crm_account_name,'') != COALESCE(previous_parent_name,''))
        OVER (PARTITION BY dim_crm_account_id ORDER BY snapshot_date) AS parent_name_change_group
    FROM prep_crm_account_daily_snapshot
    WHERE snapshot_date >= COALESCE(
      (SELECT MAX(last_run_at) FROM {{ this }}), 
      DATEADD(day, -3, CURRENT_DATE())
    )
    QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_crm_account_id ORDER BY snapshot_date DESC) = 1
),

name_changes AS (
  SELECT
    dim_crm_account_id,
    dim_parent_crm_account_id
  FROM account_history
  -- Only include accounts where either name changed 
  WHERE 
    name_change_group > 0 OR parent_name_change_group > 0

),

-- Get all records in our model that need updating based on account changes
records_to_update AS (
  
  -- Records where the direct account ID has changed
  SELECT behavior_structured_event_pk
  FROM {{ this }} existing
  INNER JOIN name_changes
    ON existing.dim_crm_account_id = name_changes.dim_crm_account_id
  
  UNION 
  
  -- Records where the parent account ID has changed
  SELECT behavior_structured_event_pk
  FROM {{ this }} existing
  INNER JOIN name_changes
    ON existing.dim_parent_crm_account_id = name_changes.dim_parent_crm_account_id
),
{% endif %}

, fct_behavior_structured_event AS (

 SELECT
  {{ dbt_utils.star(from=ref('fct_behavior_structured_event'), except=["CREATED_BY",
    "UPDATED_BY","CREATED_DATE","UPDATED_DATE","MODEL_CREATED_DATE","MODEL_UPDATED_DATE","DBT_UPDATED_AT","DBT_CREATED_AT",
    "MODEL_ENGINE","MODEL_NAME","PREFIX_LENGTH","SUFFIX_LENGTH","LANGUAGE","USER_AGENT","DELIVERY_TYPE","API_STATUS_CODE","NAMESPACE_IDS","DIM_INSTANCE_ID","HOST_NAME"]) }}
  FROM {{ ref('fct_behavior_structured_event') }}
  WHERE behavior_at >= '2023-08-25'
    AND has_code_suggestions_context = TRUE
    AND app_id IN ('gitlab_ai_gateway', 'gitlab_ide_extension') --"official" Code Suggestions app_ids
    AND NOT (IFNULL(ide_name, '') = 'Visual Studio Code' AND IFNULL(extension_version, '') = '3.76.0') --exclude IDE events from VS Code extension version 3.76.0 (which sent duplicate events)

),

code_suggestions_context AS (

  SELECT
    {{ dbt_utils.star(from=ref('fct_behavior_structured_event_code_suggestion'), except=["CREATED_BY",
    "UPDATED_BY","CREATED_DATE","UPDATED_DATE","MODEL_CREATED_DATE","MODEL_UPDATED_DATE","DBT_UPDATED_AT","DBT_CREATED_AT"]) }}
  FROM fct_behavior_structured_event_code_suggestion
  {% if is_incremental() %}
      AND (
        behavior_at >= (SELECT MAX(behavior_at) FROM {{ this }})
        -- OR condition for records with account name changes 
        OR behavior_structured_event_pk IN (SELECT behavior_structured_event_pk FROM records_to_update)
      )

  {% endif %}

),

flattened_ids AS (
  SELECT 
    behavior_structured_event_pk,
    f.value AS dim_crm_account_id
  FROM fct_behavior_structured_event_code_suggestion,
  LATERAL FLATTEN(input => dim_crm_account_ids) AS f
),

account_names AS (
  SELECT 
    flattened_ids.behavior_structured_event_pk,
    prep_crm_account.crm_account_name,
    prep_crm_account.parent_crm_account_name
  FROM flattened_ids
  LEFT JOIN prep_crm_account
    ON flattened_ids.dim_crm_account_id = prep_crm_account.dim_crm_account_id
), 

derived_account_names AS (

  SELECT 
    behavior_structured_event_pk,
    ARRAY_AGG(DISTINCT crm_account_name)        AS crm_account_names,
    ARRAY_AGG(DISTINCT parent_crm_account_name) AS parent_crm_account_names,
    ARRAY_SIZE(crm_account_names)               AS count_crm_account_names,
    ARRAY_SIZE(parent_crm_account_names)        AS count_parent_crm_account_names,
    IFF(
      count_crm_account_names = 1,
      GET(crm_account_names, 0)::VARCHAR, NULL
    )                                           AS crm_account_name,
    IFF(
      count_parent_crm_account_names = 1,
      GET(parent_crm_account_names, 0)::VARCHAR, NULL
    )                                           AS parent_crm_account_name,
  FROM account_names
  GROUP BY behavior_structured_event_pk
),

filtered_code_suggestion_events AS (

  SELECT
    code_suggestions_context.behavior_structured_event_pk,
    CURRENT_TIMESTAMP()                        AS last_run_at,
    code_suggestions_context.behavior_at,
    code_suggestions_context.behavior_at::DATE AS behavior_date,
    fct_behavior_structured_event.app_id,
    dim_behavior_event.event_category,
    dim_behavior_event.event_action,
    dim_behavior_event.event_label,
    dim_behavior_event.event_property,
    code_suggestions_context.language,
    code_suggestions_context.delivery_type,
    code_suggestions_context.model_engine,
    code_suggestions_context.model_name,
    code_suggestions_context.prefix_length,
    code_suggestions_context.suffix_length,
    code_suggestions_context.api_status_code,
    fct_behavior_structured_event.extension_name,
    fct_behavior_structured_event.extension_version,
    fct_behavior_structured_event.ide_name,
    fct_behavior_structured_event.ide_vendor,
    fct_behavior_structured_event.ide_version,
    fct_behavior_structured_event.language_server_version,
    fct_behavior_structured_event.contexts,
    code_suggestions_context.code_suggestions_context,
    fct_behavior_structured_event.ide_extension_version_context,
    fct_behavior_structured_event.has_code_suggestions_context,
    fct_behavior_structured_event.has_ide_extension_version_context,
    code_suggestions_context.dim_instance_id,
    code_suggestions_context.host_name,
    code_suggestions_context.is_streaming,
    code_suggestions_context.gitlab_global_user_id,
    code_suggestions_context.suggestion_source,
    code_suggestions_context.is_invoked,
    code_suggestions_context.options_count,
    code_suggestions_context.accepted_option,
    code_suggestions_context.has_advanced_context,
    code_suggestions_context.is_direct_connection,
    code_suggestions_context.namespace_ids,
    code_suggestions_context.ultimate_parent_namespace_ids,
    code_suggestions_context.dim_installation_ids,
    code_suggestions_context.host_names,
    code_suggestions_context.subscription_names,
    code_suggestions_context.dim_crm_account_ids,
    derived_account_names.crm_account_names,
    derived_account_names.parent_crm_account_names,
    derived_account_names.crm_account_name,
    derived_account_names.parent_crm_account_name,
    code_suggestions_context.dim_parent_crm_account_ids,
    code_suggestions_context.dim_crm_account_id,
    code_suggestions_context.dim_parent_crm_account_id,
    code_suggestions_context.subscription_name,
    code_suggestions_context.ultimate_parent_namespace_id,
    code_suggestions_context.dim_installation_id,
    code_suggestions_context.installation_host_name,
    code_suggestions_context.product_deployment_type,
    code_suggestions_context.namespace_is_internal,
    code_suggestions_context.installation_is_internal,
    code_suggestions_context.gsc_instance_version,
    code_suggestions_context.total_context_size_bytes,
    code_suggestions_context.content_above_cursor_size_bytes,
    code_suggestions_context.content_below_cursor_size_bytes,
    code_suggestions_context.context_items,
    code_suggestions_context.context_items_count,
    code_suggestions_context.input_tokens,
    code_suggestions_context.output_tokens,
    code_suggestions_context.context_tokens_sent,
    code_suggestions_context.context_tokens_used,
    code_suggestions_context.debounce_interval,
    code_suggestions_context.region,
    code_suggestions_context.resolution_strategy
  FROM code_suggestions_context
  INNER JOIN fct_behavior_structured_event
    ON code_suggestions_context.behavior_structured_event_pk = fct_behavior_structured_event.behavior_structured_event_pk
  LEFT JOIN dim_behavior_event
    ON fct_behavior_structured_event.dim_behavior_event_sk = dim_behavior_event.dim_behavior_event_sk
  LEFT JOIN derived_account_names
    ON code_suggestions_context.behavior_structured_event_pk = derived_account_names.behavior_structured_event_pk

)

SELECT *
FROM filtered_code_suggestion_events
