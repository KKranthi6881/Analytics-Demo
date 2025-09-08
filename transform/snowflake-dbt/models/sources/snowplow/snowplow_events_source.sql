{{ config(
    materialized = 'incremental',
    unique_key = "event_id",
    post_hook =["{{ rolling_window_delete('behavior_at','month', 25) }}"],
    on_schema_change = "sync_all_columns",
    cluster_by = ['behavior_at::DATE'],
    automatic_clustering = true,
    snowflake_warehouse = generate_warehouse_name('XL')
) }}


{% set change_form = ['formId','elementId','nodeName','type','elementClasses','value'] %}
{% set submit_form = ['formId','formClasses','elements'] %}
{% set focus_form = ['formId','elementId','nodeName','elementType','elementClasses','value'] %}
{% set link_click = ['elementId','elementClasses','elementTarget','targetUrl','elementContent'] %}
{% set track_timing = ['category','variable','timing','label'] %}


WITH clean_events as (

    SELECT *
    FROM {{ ref('snowplow_event_counts') }}
    WHERE event_count = 1

),


filtered_source as (

    SELECT 
      snowplow_gitlab_good_events_sample_source.* EXCLUDE(contexts),
      TRY_PARSE_JSON(contexts)                                          AS contexts
    FROM {{ ref('snowplow_gitlab_good_events_sample_source') }}
    INNER JOIN clean_events
      ON event_id = clean_events.clean_event_id
      AND uploaded_at = clean_events.last_uploaded_at
    {% if is_incremental() %}

      AND derived_tstamp > (SELECT MAX(behavior_at)::VARCHAR FROM {{this}})

    {% endif %}

), 

renaming AS (

    SELECT 
      -- Most data types taken from https://docs.snowplow.io/docs/fundamentals/canonical-event/
      app_id::VARCHAR AS app_id,
      br_colordepth::VARCHAR                                                                                 AS browser_color_depth,
      br_cookies::BOOLEAN                                                                                    AS has_browser_cookies,
      br_family::VARCHAR                                                                                     AS browser_name,
      br_features_director::BOOLEAN                                                                          AS has_browser_features_director,
      br_features_flash::BOOLEAN                                                                             AS has_browser_features_flash,
      br_features_gears::BOOLEAN                                                                             AS has_browser_features_gears,
      br_features_java::BOOLEAN                                                                              AS has_browser_features_java,
      br_features_pdf::BOOLEAN                                                                               AS has_browser_features_pdf,
      br_features_quicktime::BOOLEAN                                                                         AS has_browser_features_quicktime,
      br_features_realplayer::BOOLEAN                                                                        AS has_browser_features_realplayer,
      br_features_silverlight::BOOLEAN                                                                       AS has_browser_features_silverlight,
      br_features_windowsmedia::BOOLEAN                                                                      AS has_browser_features_windowsmedia,
      br_lang::VARCHAR                                                                                       AS browser_language,
      br_name::VARCHAR                                                                                       AS browser_major_version,
      br_renderengine::VARCHAR                                                                               AS browser_engine,
      br_type::VARCHAR                                                                                       AS browser_type,
      br_version::VARCHAR                                                                                    AS browser_minor_version,
      br_viewheight::INT                                                                                     AS browser_view_height,
      br_viewwidth::INT                                                                                      AS browser_view_width,
      collector_tstamp::TIMESTAMP                                                                            AS collector_timestamp,
      contexts::VARIANT                                                                                      AS contexts,
      doc_charset::VARCHAR                                                                                   AS doc_charset,
      TRY_TO_TIMESTAMP(derived_tstamp)                                                                       AS derived_timestamp,
      TRY_TO_NUMERIC(doc_height)                                                                             AS doc_height,
      TRY_TO_NUMERIC(doc_width)                                                                              AS doc_width,
      domain_sessionid::VARCHAR                                                                              AS session_id,
      domain_sessionidx::INT                                                                                 AS session_index,
      domain_userid::VARCHAR                                                                                 AS user_snowplow_domain_id,
      dvce_created_tstamp::TIMESTAMP                                                                         AS device_created_timestamp,
      dvce_ismobile::BOOLEAN                                                                                 AS is_device_mobile,
      dvce_screenheight::INT                                                                                 AS device_screen_height,
      dvce_screenwidth::INT                                                                                  AS device_screen_width,
      dvce_sent_tstamp::TIMESTAMP                                                                            AS device_sent_timestamp,
      dvce_type::VARCHAR                                                                                     AS device_type,
      etl_tstamp::TIMESTAMP                                                                                  AS etl_timestamp,
      event::VARCHAR                                                                                         AS event_type,
      event_format::VARCHAR                                                                                  AS event_format,
      event_id::VARCHAR                                                                                      AS event_id,
      event_name::VARCHAR                                                                                    AS event_name,
      event_vendor::VARCHAR                                                                                  AS event_vendor,
      event_version::VARCHAR                                                                                 AS event_version,
      IFNULL(geo_city, 'Unknown')::VARCHAR                                                                   AS user_city,
      IFNULL(geo_country, 'Unknown')::VARCHAR                                                                AS user_country,
      IFNULL(geo_region, 'Unknown')::VARCHAR                                                                 AS user_region,
      IFNULL(geo_region_name, 'Unknown')::VARCHAR                                                            AS user_region_name,
      IFNULL(geo_timezone, 'Unknown')::VARCHAR                                                               AS user_timezone_name,
      name_tracker::VARCHAR                                                                                  AS name_tracker,
      network_userid::VARCHAR                                                                                AS network_user_id,
      os_family::VARCHAR                                                                                     AS os,
      os_manufacturer::VARCHAR                                                                               AS os_manufacturer,
      os_name::VARCHAR                                                                                       AS os_name,
      os_timezone::VARCHAR                                                                                   AS os_timezone,
      page_referrer::VARCHAR                                                                                 AS referrer_url,
      page_title::VARCHAR                                                                                    AS page_title,
      page_url::VARCHAR                                                                                      AS page_url,
      page_urlfragment::VARCHAR                                                                              AS page_url_fragment,
      page_urlhost::VARCHAR                                                                                  AS page_url_host,
      page_urlpath::VARCHAR                                                                                  AS page_url_path,
      page_urlport::VARCHAR                                                                                  AS page_url_port,
      page_urlquery::VARCHAR                                                                                 AS page_url_query,
      page_urlscheme::VARCHAR                                                                                AS page_url_scheme,
      platform::VARCHAR                                                                                      AS platform,
      TRY_TO_NUMERIC(pp_xoffset_max)                                                                         AS pp_xoffset_max,
      TRY_TO_NUMERIC(pp_xoffset_min)                                                                         AS pp_xoffset_min,
      TRY_TO_NUMERIC(pp_yoffset_max)                                                                         AS pp_yoffset_max,
      TRY_TO_NUMERIC(pp_yoffset_min)                                                                         AS pp_yoffset_min,
      refr_urlfragment::VARCHAR                                                                              AS referrer_url_fragment,
      refr_urlhost::VARCHAR                                                                                  AS referrer_url_host,
      refr_urlpath::VARCHAR                                                                                  AS referrer_url_path,
      refr_urlport::VARCHAR                                                                                  AS referrer_url_port,
      refr_urlquery::VARCHAR                                                                                 AS referrer_url_query,
      refr_urlscheme::VARCHAR                                                                                AS referrer_url_scheme,
      se_action::VARCHAR                                                                                     AS event_action,
      se_category::VARCHAR                                                                                   AS event_category,
      se_label::VARCHAR                                                                                      AS event_label,
      se_property::VARCHAR                                                                                   AS event_property,
      se_value::DECIMAL                                                                                      AS event_value,
      unstruct_event::VARIANT                                                                                AS unstructured_event,
      user_fingerprint::INT                                                                                  AS user_fingerprint,
      useragent::VARCHAR                                                                                     AS useragent,
      v_collector::VARCHAR                                                                                   AS collector_version,
      v_etl::VARCHAR                                                                                         AS etl_version,
      v_tracker::VARCHAR                                                                                     AS tracker_version,
      uploaded_at::TIMESTAMP                                                                                 AS uploaded_at
    FROM filtered_source


), 
{# 
schema_fields AS (
    /*
    Dynamic schema field discovery from the snowplow_gitlab_context_columns model.
    This CTE queries the discovered context fields and prepares them for dynamic column generation.
    
    This approach eliminates the need for manual maintenance of context column definitions
    by automatically discovering new fields from Snowplow events and generating the appropriate
    SQL for context extraction and field aliasing.
    */
    SELECT
      schema_name,
      -- Remove version from schema URL and add wildcard for schema evolution compatibility
      -- Example: 'iglu:com.gitlab/gitlab_standard/jsonschema/1-0-4' becomes 'iglu:com.gitlab/gitlab_standard/jsonschema/%'
      REGEXP_REPLACE(discovery_schema_url, '/[0-9]+-[0-9]+-[0-9]+$', '/%') AS schema_url,
      ARRAY_AGG(
        OBJECT_CONSTRUCT(
          'field', column_name,
          'alias', field_name,
          -- Map Snowflake data types to appropriate SQL types
          -- VARCHAR is the default, so we only specify non-VARCHAR types
          'data_type', CASE 
            WHEN column_data_type = 'INTEGER' THEN 'INT'      -- Snowflake INTEGER -> INT
            WHEN column_data_type = 'BOOLEAN' THEN 'BOOLEAN'  -- Snowflake BOOLEAN -> BOOLEAN
            WHEN column_data_type = 'VARIANT' THEN 'VARIANT'  -- Snowflake VARIANT -> VARIANT
            WHEN column_data_type = 'TIMESTAMP' THEN 'TIMESTAMP' -- Snowflake TIMESTAMP -> TIMESTAMP
            WHEN column_data_type != 'VARCHAR' THEN column_data_type  -- Other types as-is
            ELSE 'VARCHAR'  -- Default to VARCHAR
          END,
          -- Special handling for complex fields that require custom SQL logic
          'formula', CASE
            -- Convert migration_keys array to comma-separated string for gitlab_experiment context
            WHEN column_name = 'migration_keys' AND schema_name = 'gitlab_experiment' 
              THEN 'ARRAY_TO_STRING(gitlab_experiment_context[''migration_keys'']::VARIANT, '', '')'
            -- Handle null string values in options_count for code_suggestions_context
            WHEN column_name = 'options_count' AND schema_name = 'code_suggestions_context'
              THEN 'NULLIF(code_suggestions_context[''options_count'']::VARCHAR, ''null'')'
            ELSE NULL  -- Use default field extraction logic
          END
        )
      ) AS field_list
    FROM {{ ref('snowplow_gitlab_context_columns') }}
    GROUP BY schema_name, schema_url
    ORDER BY schema_name
), #}

context_flattening AS (

    SELECT 

      renaming.*,

      /*
      Dynamic context columns generated from the snowplow_gitlab_context_columns model.
      This automatically extracts and aliases all discovered context fields,
      eliminating the need for manual column maintenance.
      
      The macro queries the model at compile time to generate the SQL,
      which works efficiently with the schema_fields CTE defined above.
      */
      {{ extract_snowplow_contexts() }},
      {{ unpack_unstructured_event('unstructured_event', change_form, 'change_form', 'change_form') }},
      {{ unpack_unstructured_event('unstructured_event', submit_form, 'submit_form', 'submit_form') }},
      {{ unpack_unstructured_event('unstructured_event', focus_form, 'focus_form', 'focus_form') }},
      {{ unpack_unstructured_event('unstructured_event', link_click, 'link_click', 'link_click') }},
      {{ unpack_unstructured_event('unstructured_event', track_timing, 'track_timing', 'track_timing') }}

    FROM renaming

),

  derived_fields AS (

    SELECT 

      context_flattening.* EXCLUDE(os_timezone, is_device_mobile),

      -- Derived Fields
      COALESCE(gitlab_standard_instance_version, code_suggestions_context_gitlab_instance_version)                                                                     AS instance_version,
      COALESCE(gitlab_standard_instance_id, code_suggestions_context_gitlab_instance_id)                                                                               AS dim_instance_id,
      COALESCE(gitlab_standard_host_name, code_suggestions_context_gitlab_host_name)                                                                                   AS host_name,
      COALESCE(gitlab_standard_global_user_id, code_suggestions_context_gitlab_global_user_id)                                                                         AS gitlab_global_user_id,
      COALESCE(gitlab_standard_model_engine, code_suggestions_context_model_engine)                                                                                    AS model_engine,
      COALESCE(gitlab_standard_model_name, code_suggestions_context_model_name)                                                                                        AS model_name,
      COALESCE(gitlab_standard_input_tokens, code_suggestions_context_input_tokens)                                                                                    AS input_tokens,
      COALESCE(gitlab_standard_output_tokens, code_suggestions_context_output_tokens)                                                                                  AS output_tokens,
      COALESCE(gitlab_standard_feature_enablement_type, code_suggestions_context_gitlab_feature_enablement_type)                                                       AS feature_enablement_type,
      COALESCE(gitlab_standard_realm, code_suggestions_context_gitlab_realm)                                                                                           AS realm,
      ARRAY_SIZE(code_suggestions_context_context_items)                                                                                                               AS context_items_count,
      CASE
        WHEN realm IN ('SaaS','saas')
          THEN 'SaaS'
        WHEN realm IN ('Self-Managed','self-managed')
          THEN 'Self-Managed'
        WHEN realm IS NULL
          THEN NULL
        ELSE realm
      END                                                                                                                                                              AS product_delivery_type,
      IFF(gitlab_standard_google_analytics_id = '', 
          NULL,
          SPLIT_PART(gitlab_standard_google_analytics_id, '.', 3) || '.' || SPLIT_PART(gitlab_standard_google_analytics_id, '.', 4)
          )::VARCHAR                                                                                                                                                  AS google_analytics_client_id,
      COALESCE(
        IFF(code_suggestions_context_gitlab_saas_duo_pro_namespace_ids = '[]', NULL, code_suggestions_context_gitlab_saas_duo_pro_namespace_ids),
        IFF(code_suggestions_context_gitlab_saas_namespace_ids = '[]', NULL, code_suggestions_context_gitlab_saas_namespace_ids)
        )                                                                                                                                                              AS namespace_ids,

      IFF(REGEXP_LIKE(event_label, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'),
                                          'identifier_containing_numbers', event_label)                                                                                 AS clean_event_label,
      {{ clean_url('page_url_path') }}                                                                                                                                  AS clean_url_path,
      REPLACE(
          CASE
            WHEN os_timezone = 'Asia/Calcutt' THEN 'Asia/Calcutta'
            WHEN os_timezone = 'Asia/Rangoo' THEN 'Asia/Rangoon'
            WHEN os_timezone = 'Asia/Shangh' THEN 'Asia/Shanghai'
            WHEN os_timezone = 'America/Buenos_Airesnos_Aires' THEN 'America/Buenos_Aires'
            WHEN os_timezone = 'Asia/SaigonMinh' THEN 'Asia/Ho_Chi_Minh'
            WHEN os_timezone = 'Asia/Singaporen27lirczxx' THEN 'Asia/Singapore'
            WHEN os_timezone = 'Etc/Unknown' THEN NULL
            WHEN os_timezone = 'America/A' THEN NULL
            WHEN os_timezone = 'SystemV/EST5' THEN NULL
            WHEN os_timezone = 'SystemV/HST10' THEN NULL
            WHEN os_timezone = 'EuropeALondon' THEN 'Europe/London'
            WHEN os_timezone = 'SystemV/CST6' THEN NULL
            WHEN os_timezone = 'America/New_York01ix691pvh' THEN NULL
            WHEN os_timezone = 'America/Coyhaique' THEN NULL
            WHEN os_timezone = '9072hrct3fqlaw0xcgxjbdbltczan6sukm8evij7' THEN NULL
            WHEN os_timezone = 'cbbkv8gayz' THEN NULL
            WHEN REGEXP_INSTR(os_timezone, 'oastify.com') != 0 THEN NULL
            WHEN os_timezone = 'SystemV/MST7' THEN NULL
            WHEN os_timezone = 'UTC' THEN 'UTC'
            WHEN LEFT(os_timezone, 13) = 'Europe/Zurich' THEN 'Europe/Zurich'
            WHEN NOT REGEXP_LIKE(os_timezone,'^[A-Za-z0-9_+-]+\/[A-Za-z0-9_+-]+(\/[A-Za-z0-9_+-]+)*$') THEN NULL
            ELSE os_timezone
          END,
        '%2F', '/'
        )                                                                                                                                                   AS os_timezone,
      IFF(
        DATE_PART('year', derived_timestamp) > 1970,
        derived_timestamp, 
        collector_timestamp
        )::TIMESTAMP                                                                                                                                        AS behavior_at,
      IFF(device_type = 'Tablet' AND is_device_mobile::BOOLEAN = TRUE, FALSE, is_device_mobile::BOOLEAN)::BOOLEAN                                           AS is_device_mobile,
      /* Deployment type:

      - Dedicated: Check app_id suffix first as it's the most specific identifier
      - SM: Check app_id suffix or Self-Managed delivery type 
      - GitLab.com: Default for remaining SaaS instances or specific instance ID

      This order helps avoid misclassifying Dedicated instances as GitLab.com
      */
      CASE  
        WHEN app_id LIKE '%_dedicated' THEN 'Dedicated'
        WHEN app_id LIKE '%_sm' OR product_delivery_type = 'Self-Managed' THEN 'Self-Managed'
        WHEN product_delivery_type = 'SaaS' OR dim_instance_id = 'ea8bf810-1d6f-4a6a-b4fd-93e8cbd8b57f' THEN 'GitLab.com'
      END                                                                                                                                                            AS product_deployment_type,
      CASE
        WHEN LENGTH(unstructured_event) > 0 AND TRY_PARSE_JSON(unstructured_event) IS NULL
          THEN TRUE
        ELSE FALSE 
      END                                                                                                                                                            AS is_bad_unstructed_event,
      REGEXP_REPLACE(page_url, '^https?:\/\/')                                                                                                                       AS page_url_host_path,
      REGEXP_REPLACE(referrer_url, '^https?:\/\/')                                                                                                                  AS referrer_url_host_path,
     IFF(app_id IS NOT NULL
         AND derived_timestamp IS NOT NULL
         AND (
         (
           -- js backend tracker
           tracker_version LIKE 'js%'
           AND COALESCE(lower(page_url), '') NOT LIKE 'http://localhost:%'
         )
         OR
         (
           -- ruby backend tracker
           tracker_version LIKE 'rb%'
         )
         OR
         (
           -- code suggestions events
           tracker_version LIKE 'py%'
         )
         OR
         (
           -- jetbrains plugin events
           tracker_version LIKE 'java%'
         )
        )
        AND IFF(event_name IN ('submit_form', 'focus_form', 'change_form') AND derived_timestamp < '2021-05-26'
            , FALSE
            , TRUE)
        , TRUE
        , FALSE
        )                                                                                                                                                       AS is_good_snowplow_record,
      CASE
        WHEN app_id = 'gitlab-staging' THEN TRUE
        WHEN LOWER(page_url) LIKE 'https://staging.gitlab.com/%' THEN TRUE
        WHEN LOWER(page_url) LIKE 'https://customers.stg.gitlab.com/%' THEN TRUE
        ELSE FALSE
      END                                                                                                                                                       AS is_staging_event,
      {{dbt_utils.get_url_parameter(field='page_url_query', url_parameter='glm_source')}}                                                                        AS glm_source,

      -- cut flags
      IFF(
          event_name IN ('page_ping', 'page_view')
          AND session_id IS NOT NULL
          AND session_index IS NOT NULL
          AND user_snowplow_domain_id IS NOT NULL
          , TRUE
          , FALSE
          )::BOOLEAN                                                                                                                                           AS is_page_view_event

    FROM context_flattening

)

SELECT *
FROM derived_fields