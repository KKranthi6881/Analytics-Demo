{{ config(
    materialized = 'incremental',
    unique_key = "event_id",
    post_hook =["{{ rolling_window_delete('behavior_at','month', 25) }}"],
    on_schema_change = "sync_all_columns",
    cluster_by = ['event', 'behavior_at::DATE'],
    automatic_clustering = true,
    full_refresh = only_force_full_refresh(),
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

events_with_flattened_columns AS (

     SELECT
      filtered_source.*,

      -- GitLab Standard Context Columns
      {{
        snowplow_schema_field_aliasing(
          schema='iglu:com.gitlab/gitlab_standard/jsonschema/%',
          context_name='gitlab_standard',
          field_alias_datatype_list=[
            {'field':'environment'},
            {'field':'extra', 'formula':"TRY_PARSE_JSON(gitlab_standard_context['extra'])", 'data_type':'variant'},
            {'field':'namespace_id', 'data_type':'number'},
            {'field':'plan'},
            {'field':'google_analytics_id'},
            {'field':'project_id', 'data_type':'number'},
            {'field':'user_id', 'alias':'pseudonymized_user_id'},
            {'field':'source'},
            {'field':'is_gitlab_team_member',},
            {'field':'feature_enabled_by_namespace_ids'},
            {'field':'instance_id', 'alias':"gsc_instance_id"},
            {'field':'instance_version'},
            {'field':'host_name', 'alias':"gsc_host_name"},
            {'field':'realm', 'alias':"gsc_realm"},
            {'field':'global_user_id'},
            {'field':'correlation_id'},
            {'field':'interface'},
            {'field':'client_type'},
            {'field':'client_name'},
            {'field':'client_version'},
            {'field':'feature_category'},
            {'field':'input_tokens', 'data_type':'int', 'alias':'gsc_input_tokens'},
            {'field':'output_tokens', 'data_type':'int', 'alias':'gsc_output_tokens'},
            {'field':'total_tokens', 'data_type':'int'},
            {'field':'model_engine','alias':'gsc_model_engine'},
            {'field':'model_name','alias':'gsc_model_name'},
            {'field':'model_provider'},
            {'field':'feature_enablement_type'},
            {'field':'unique_instance_id'},
            {'field':'ultimate_parent_namespace_id'}
            ]
        )
      }},
      IFF(google_analytics_id = '', 
          NULL,
          SPLIT_PART(google_analytics_id, '.', 3) || '.' || SPLIT_PART(google_analytics_id, '.', 4)
          )::VARCHAR                                                                                                                                           AS google_analytics_client_id,
      CASE
        WHEN gsc_realm IN ('SaaS','saas')
          THEN 'SaaS'
        WHEN gsc_realm IN ('Self-Managed','self-managed')
          THEN 'Self-Managed'
        WHEN gsc_realm IS NULL
          THEN NULL
        ELSE gsc_realm
      END                                                                                                                                                     AS gsc_delivery_type,

      -- Web Page Context Columns
       {{
        snowplow_schema_field_aliasing(
          schema='iglu:com.snowplowanalytics.snowplow/web_page/jsonschema/%',
          context_name='web_page',
          field_alias_datatype_list=[
            {'field':'id', 'alias':'web_page_id'}
            ]
        )
      }},

      -- GitLab Experiment Context Columns
      {{
        snowplow_schema_field_aliasing(
          schema='iglu:com.gitlab/gitlab_experiment/jsonschema/%',
          context_name='gitlab_experiment',
          field_alias_datatype_list=[
            {'field':'experiment', 'alias':'experiment_name'},
            {'field':'key', 'alias':'experiment_context_key'},
            {'field':'variant', 'alias':'experiment_variant'},
            {'field':'migration_keys', 'formula':"ARRAY_TO_STRING(gitlab_experiment_context['migration_keys']::VARIANT, ', ')", 'alias':'experiment_migration_keys'}
            ]
        )
      }},

      -- Code Suggestions Context Columns
      {{
        snowplow_schema_field_aliasing(
          schema='iglu:com.gitlab/code_suggestions_context/jsonschema/%',
          context_name='code_suggestions',
          field_alias_datatype_list=[
            {'field':'model_engine'},
            {'field':'model_name'},
            {'field':'prefix_length', 'data_type':'int'},
            {'field':'suffix_length', 'data_type':'int'},
            {'field':'language'},
            {'field':'user_agent'},
            {'field':'gitlab_realm'},
            {'field':'api_status_code', 'data_type':'int'},
            {'field':'gitlab_saas_namespace_ids', 'alias':'saas_namespace_ids'},
            {'field':'gitlab_saas_duo_pro_namespace_ids', 'alias':'duo_namespace_ids'},
            {'field':'gitlab_instance_id', 'alias':'instance_id'},
            {'field':'gitlab_host_name', 'alias':'host_name'},
            {'field':'is_streaming', 'data_type':'boolean'},
            {'field':'gitlab_global_user_id'},
            {'field':'suggestion_source'},
            {'field':'is_invoked', 'data_type':'boolean'},
            {'field':'options_count', 'formula':"NULLIF(code_suggestions_context['options_count']::VARCHAR, 'null')", 'data_type':'number', 'alias':'options_count'},
            {'field':'accepted_option', 'data_type':'int'},
            {'field':'has_advanced_context', 'data_type':'boolean'},
            {'field':'is_direct_connection', 'data_type':'boolean'},
            {'field':'gitlab_instance_version'},
            {'field':'total_context_size_bytes', 'data_type':'int'},
            {'field':'content_above_cursor_size_bytes', 'data_type':'int'},
            {'field':'content_below_cursor_size_bytes', 'data_type':'int'},
            {'field':'context_items', 'data_type':'variant'},
            {'field':'input_tokens', 'data_type':'int'},
            {'field':'output_tokens', 'data_type':'int'},
            {'field':'context_tokens_sent', 'data_type':'int'},
            {'field':'context_tokens_used', 'data_type':'int'},
            {'field':'debounce_interval', 'data_type':'int'},
            {'field':'region'},
            {'field': 'context_items_resolution_strategies_summary', 'alias': 'resolution_strategies', 'data_type':'variant'},
            {'field':'gitlab_feature_enablement_type'}
            ]
        )
      }},
      CASE
        WHEN gitlab_realm IN ('SaaS','saas')
          THEN 'SaaS'
        WHEN gitlab_realm IN ('Self-Managed','self-managed')
          THEN 'Self-Managed'
        WHEN gitlab_realm IS NULL
          THEN NULL
        ELSE gitlab_realm
      END                                                                                                                                                     AS delivery_type,
      COALESCE(
        IFF(duo_namespace_ids = '[]', NULL, duo_namespace_ids),
        IFF(saas_namespace_ids = '[]', NULL, saas_namespace_ids)
        )                                                                                                                                                     AS namespace_ids,

      -- IDE Extension Version Context Columns
      {{
        snowplow_schema_field_aliasing(
          schema='iglu:com.gitlab/ide_extension_version/jsonschema/%',
          context_name='ide_extension_version',
          field_alias_datatype_list=[
            {'field':'extension_name'},
            {'field':'extension_version'},
            {'field':'ide_name'},
            {'field':'ide_vendor'},
            {'field':'ide_version'},
            {'field':'language_server_version'}
            ]
        )
      }},

      -- Service Ping Context Columns
      {{
        snowplow_schema_field_aliasing(
          schema='iglu:com.gitlab/gitlab_service_ping/jsonschema/%',
          context_name='gitlab_service_ping',
          field_alias_datatype_list=[
            {'field':'event_name', 'alias':'redis_event_name'},
            {'field':'key_path'},
            {'field':'data_source'}
            ]
        )
      }},

      -- Performance Timing Context Columns
      {{
        snowplow_schema_field_aliasing(
          schema='iglu:org.w3/PerformanceTiming/jsonschema/%',
          context_name='performance_timing',
          field_alias_datatype_list=[
            {'field':'connectEnd', 'data_type':'int', 'alias':'connect_end'},
            {'field':'connectStart', 'data_type':'int', 'alias':'connect_start'},
            {'field':'domComplete', 'data_type':'int', 'alias':'dom_complete'},
            {'field':'domContentLoadedEventEnd', 'data_type':'int', 'alias':'dom_content_loaded_event_end'},
            {'field':'domContentLoadedEventStart', 'data_type':'int', 'alias':'dom_content_loaded_event_start'},
            {'field':'domInteractive', 'data_type':'int', 'alias':'dom_interactive'},
            {'field':'domLoading', 'data_type':'int', 'alias':'dom_loading'},
            {'field':'domainLookupEnd', 'data_type':'int', 'alias':'domain_lookup_end'},
            {'field':'domainLookupStart', 'data_type':'int', 'alias':'domain_lookup_start'},
            {'field':'fetchStart', 'data_type':'int', 'alias':'fetch_start'},
            {'field':'loadEventEnd', 'data_type':'int', 'alias':'load_event_end'},
            {'field':'loadEventStart', 'data_type':'int', 'alias':'load_event_start'},
            {'field':'navigationStart', 'data_type':'int', 'alias':'navigation_start'},
            {'field':'redirectEnd', 'data_type':'int', 'alias':'redirect_end'},
            {'field':'redirectStart', 'data_type':'int', 'alias':'redirect_start'},
            {'field':'requestStart', 'data_type':'int', 'alias':'request_start'},
            {'field':'responseEnd', 'data_type':'int', 'alias':'response_end'},
            {'field':'responseStart', 'data_type':'int', 'alias':'response_start'},
            {'field':'secureConnectionStart', 'data_type':'int', 'alias':'secure_connection_start'},
            {'field':'unloadEventEnd', 'data_type':'int', 'alias':'unload_event_end'},
            {'field':'unloadEventStart', 'data_type':'int', 'alias':'unload_event_start'}
            ]
        )
      }},
      {{ unpack_unstructured_event(change_form, 'change_form', 'cf') }},
      {{ unpack_unstructured_event(submit_form, 'submit_form', 'sf') }},
      {{ unpack_unstructured_event(focus_form, 'focus_form', 'ff') }},
      {{ unpack_unstructured_event(link_click, 'link_click', 'lc') }},
      {{ unpack_unstructured_event(track_timing, 'track_timing', 'tt') }}

    FROM filtered_source

), 

derived_fields AS (

  SELECT 
    * EXCLUDE (instance_version,gitlab_instance_version,gsc_delivery_type,delivery_type,gsc_instance_id,gsc_host_name,host_name,instance_id,global_user_id,gitlab_global_user_id,gsc_model_engine, model_engine,gsc_model_name, model_name,gsc_input_tokens, input_tokens,gsc_output_tokens, output_tokens, gitlab_feature_enablement_type, feature_enablement_type,os_timezone),
    COALESCE(instance_version, gitlab_instance_version)                                                                                                       AS instance_version,
    COALESCE(gsc_delivery_type, delivery_type)                                                                                                                AS delivery_type,
    COALESCE(gsc_instance_id, instance_id)                                                                                                                    AS instance_id,
    COALESCE(gsc_host_name, host_name)                                                                                                                        AS host_name,
    COALESCE(global_user_id, gitlab_global_user_id)                                                                                                           AS gitlab_global_user_id,
    ARRAY_SIZE(context_items)                                                                                                                                 AS context_items_count,
    COALESCE(gsc_model_engine, model_engine)                                                                                                                  AS model_engine,
    COALESCE(gsc_model_name, model_name)                                                                                                                      AS model_name,
    COALESCE(gsc_input_tokens, input_tokens)                                                                                                                  AS input_tokens,
    COALESCE(gsc_output_tokens, output_tokens)                                                                                                                AS output_tokens,
    COALESCE(feature_enablement_type, gitlab_feature_enablement_type)                                                                                         AS feature_enablement_type,
    IFF(REGEXP_LIKE(se_label, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'),
                                          'identifier_containing_numbers', se_label)                                                                            AS clean_event_label,
    {{ clean_url('page_urlpath') }}                                                                                                                             AS clean_url_path,
    /* Deployment type:

    - Dedicated: Check app_id suffix first as it's the most specific identifier
    - SM: Check app_id suffix or Self-Managed delivery type 
    - GitLab.com: Default for remaining SaaS instances or specific instance ID

    This order helps avoid misclassifying Dedicated instances as GitLab.com
    */
    CASE  
      WHEN app_id LIKE '%_dedicated' THEN 'Dedicated'
      WHEN app_id LIKE '%_sm' OR delivery_type = 'Self-Managed' THEN 'Self-Managed'
      WHEN delivery_type = 'SaaS' OR instance_id = 'ea8bf810-1d6f-4a6a-b4fd-93e8cbd8b57f' THEN 'GitLab.com'
    END                                                                                                                                                         AS deployment_type,
    CASE
      WHEN LENGTH(unstruct_event) > 0 AND TRY_PARSE_JSON(unstruct_event) IS NULL
        THEN TRUE
      ELSE FALSE 
    END                                                                                                                                                         AS is_bad_unstructed_event,
    REGEXP_REPLACE(page_url, '^https?:\/\/')                                                                                                                    AS page_url_host_path,
    REGEXP_REPLACE(page_referrer, '^https?:\/\/')                                                                                                               AS referrer_url_host_path,
    'GitLab'                                                                                                                                                    AS infra_source,
     IFF(app_id IS NOT NULL
         AND derived_tstamp IS NOT NULL
         AND (
         (
           -- js backend tracker
           v_tracker LIKE 'js%'
           AND COALESCE(lower(page_url), '') NOT LIKE 'http://localhost:%'
         )
         OR
         (
           -- ruby backend tracker
           v_tracker LIKE 'rb%'
         )
         OR
         (
           -- code suggestions events
           v_tracker LIKE 'py%'
         )
         OR
         (
           -- jetbrains plugin events
           v_tracker LIKE 'java%'
         )
        )
        AND IFF(event_name IN ('submit_form', 'focus_form', 'change_form') AND derived_tstamp < '2021-05-26'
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
      {{dbt_utils.get_url_parameter(field='page_urlquery', url_parameter='glm_source')}}                                                                        AS glm_source,

      -- cut flags
      IFF(
          event_name IN ('page_ping', 'page_view')
          AND domain_sessionid IS NOT NULL
          AND domain_sessionidx IS NOT NULL
          AND domain_userid IS NOT NULL
          , TRUE
          , FALSE
          )                                                                                                                                                     AS is_page_view_event,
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
        DATE_PART('year', TRY_TO_TIMESTAMP(derived_tstamp)) > 1970,
        derived_tstamp, 
        collector_tstamp
        )                                                                                                                                                   AS behavior_at,
      IFF(dvce_type = 'Tablet' AND dvce_ismobile::BOOLEAN = TRUE, FALSE, dvce_ismobile::BOOLEAN)                                                            AS is_device_mobile
  FROM events_with_flattened_columns

), renaming AS (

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
      behavior_at::TIMESTAMP                                                                                 AS behavior_at,
      doc_charset::VARCHAR                                                                                   AS doc_charset,
      TRY_TO_NUMERIC(doc_height)                                                                             AS doc_height,
      TRY_TO_NUMERIC(doc_width)                                                                              AS doc_width,
      domain_sessionid::VARCHAR                                                                              AS session_id,
      domain_sessionidx::INT                                                                                 AS session_index,
      domain_userid::VARCHAR                                                                                 AS user_snowplow_domain_id,
      dvce_created_tstamp::TIMESTAMP                                                                         AS device_created_timestamp,
      is_device_mobile::BOOLEAN                                                                              AS is_device_mobile,
      dvce_screenheight::INT                                                                                 AS device_screen_height,
      dvce_screenwidth::INT                                                                                  AS device_screen_width,
      dvce_sent_tstamp::TIMESTAMP                                                                            AS device_sent_timestamp,
      dvce_type::VARCHAR                                                                                     AS device_type,
      etl_tstamp::TIMESTAMP                                                                                  AS etl_timestamp,
      event::VARCHAR                                                                                         AS event,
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
      network_userid                                                                                         AS network_user_id,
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
      lc_elementclasses                                                                                      AS link_click_element_classes,
      lc_elementcontent                                                                                      AS link_click_element_content,
      NULLIF(lc_elementid,'')::VARCHAR                                                                       AS link_click_element_id,
      lc_elementtarget                                                                                       AS link_click_element_target,
      lc_targeturl::VARCHAR                                                                                  AS link_click_target_url,
      sf_elements::VARCHAR                                                                                   AS submit_form_elements,
      sf_formclasses::VARCHAR                                                                                AS submit_form_classes,
      sf_formid::VARCHAR                                                                                     AS submit_form_id,
      cf_formid::VARCHAR                                                                                     AS change_form_id,
      cf_type::VARCHAR                                                                                       AS change_form_type,
      cf_elementid::VARCHAR                                                                                  AS change_form_element_id,
      cf_elementclasses::VARCHAR                                                                             AS change_form_element_classes,
      cf_nodename::VARCHAR                                                                                   AS change_form_node_name,
      cf_value::VARCHAR                                                                                      AS change_form_value,
      ff_elementid::VARCHAR                                                                                  AS focus_form_element_id,
      ff_nodename::VARCHAR                                                                                   AS focus_form_node_name,
      ff_elementclasses::VARCHAR                                                                             AS focus_form_element_classes,
      ff_elementtype::VARCHAR                                                                                AS focus_form_element_type,
      ff_formid::VARCHAR                                                                                     AS focus_form_form_id,
      ff_value::VARCHAR                                                                                      AS focus_form_value,
      tt_category                                                                                            AS track_timing_category,
      tt_label                                                                                               AS track_timing_label,
      tt_timing                                                                                              AS track_timing_timing,
      tt_variable                                                                                            AS track_timing_variable,
      uploaded_at::TIMESTAMP                                                                                 AS uploaded_at,
      -- context columns are currently assigned a data type in the events_with_flattned_context CTE
      -- This may change in future iterations of how we flatten these columns
      instance_version,
      delivery_type,
      instance_id,
      host_name,
      gitlab_global_user_id,
      context_items_count,
      model_engine,
      model_name,
      input_tokens,
      output_tokens,
      feature_enablement_type,
      web_page_context,
      has_web_page_context,
      web_page_id,
      gitlab_standard_context,
      has_gitlab_standard_context,
      environment,
      extra,
      namespace_id,
      plan,
      google_analytics_client_id,
      project_id,
      pseudonymized_user_id,
      source,
      is_gitlab_team_member,
      feature_enabled_by_namespace_ids,
      gitlab_experiment_context,
      has_gitlab_experiment_context,
      experiment_name,
      experiment_context_key,
      experiment_variant,
      experiment_migration_keys,
      ide_extension_version_context,
      has_ide_extension_version_context,
      extension_name,
      extension_version,
      ide_name,
      ide_vendor,
      ide_version,
      language_server_version,
      code_suggestions_context,
      has_code_suggestions_context,
      prefix_length,
      suffix_length,
      language,
      user_agent,
      api_status_code,
      duo_namespace_ids,
      saas_namespace_ids,
      namespace_ids,
      is_streaming,
      suggestion_source,
      is_invoked,
      options_count,
      accepted_option,
      has_advanced_context,
      is_direct_connection,
      gitlab_service_ping_context,
      has_gitlab_service_ping_context,
      redis_event_name,
      key_path,
      data_source,
      performance_timing_context,
      performance_timing_context_schema,
      has_performance_timing_context,
      connect_end,
      connect_start,
      dom_complete,
      dom_content_loaded_event_end,
      dom_content_loaded_event_start,
      dom_interactive,
      dom_loading,
      domain_lookup_end,
      domain_lookup_start,
      fetch_start,
      load_event_end,
      load_event_start,
      navigation_start,
      redirect_end,
      redirect_start,
      request_start,
      response_end,
      response_start,
      secure_connection_start,
      unload_event_end,
      unload_event_start,
      correlation_id,
      total_context_size_bytes,
      content_above_cursor_size_bytes,
      content_below_cursor_size_bytes,
      context_items,
      context_tokens_sent,
      context_tokens_used,
      debounce_interval,
      interface,
      client_type,
      client_name,
      client_version,
      feature_category,
      region,
      resolution_strategies,
      total_tokens,
      model_provider,
      unique_instance_id,
      ultimate_parent_namespace_id,
      clean_event_label,
      clean_url_path,
      deployment_type,
      is_bad_unstructed_event,
      page_url_host_path,
      referrer_url_host_path,
      infra_source,
      is_good_snowplow_record,
      is_staging_event,
      glm_source,

      -- Cut flags
      is_page_view_event::BOOLEAN                                                                            AS is_page_view_event

  FROM derived_fields


)

SELECT *
FROM renaming