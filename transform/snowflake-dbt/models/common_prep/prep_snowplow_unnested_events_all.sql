{{config({
    "materialized":"view",
    "tags":"product"
  })
}}

-- New version of prep_snowplow_unnested_events_all that transforms snowplow_events_source directly
-- This model converts the output from snowplow_events_source to match the expected prep_snowplow_unnested_events_all structure

WITH source_events AS (

  SELECT *
  FROM {{ ref('snowplow_events_source') }}

),

transformed AS (

  SELECT
      -- Core event fields (matching macro order)
      event_id,
      behavior_at,
      {{ dbt_utils.generate_surrogate_key([
          'event_type',
          'event_name',
          'platform',
          'gitlab_standard_environment',
          'event_category',
          'event_action',
          'event_label',
          'event_property'
          ]) }}                                                                                                         AS dim_behavior_event_sk,
      event_type                                                                                                        AS event,
      event_name,
      event_action,
      event_category,
      event_label,
      clean_event_label,
      event_property,
      event_value::VARCHAR AS event_value,
      CASE
        WHEN COALESCE(env_source, '') = 'staging' THEN TRUE
        WHEN LOWER(page_url) LIKE 'https://staging.gitlab.com/%' THEN TRUE
        WHEN LOWER(page_url) LIKE 'https://customers.stg.gitlab.com/%' THEN TRUE
        WHEN app_id ILIKE '%staging%' THEN TRUE
        ELSE FALSE
      END AS is_staging_event,
      env_source,   
      platform,
      gitlab_standard_user_id                                                                                           AS gsc_pseudonymized_user_id,
      page_url_host,
      app_id,
      product_deployment_type                                                                                           AS deployment_type,
      session_id,
      link_click_targetUrl                                                                                              AS link_click_target_url,
      NULLIF(link_click_elementId,'')                                                                                   AS link_click_element_id,
      submit_form_formId                                                                                                AS submit_form_id,
      change_form_formId                                                                                                AS change_form_id,
      change_form_type,
      change_form_elementId                                                                                             AS change_form_element_id,
      focus_form_elementId                                                                                              AS focus_form_element_id,
      focus_form_nodeName                                                                                               AS focus_form_node_name,
      browser_name,
      browser_major_version,
      browser_minor_version,
      browser_language,
      browser_engine,
      {{ dbt_utils.generate_surrogate_key([
          'browser_name',
          'browser_major_version',
          'browser_minor_version',
          'browser_language'])
          }}                                                                                                            AS dim_behavior_browser_sk,
      gitlab_standard_environment                                                                                       AS environment,
      tracker_version,
      contexts,
      device_created_at                                                                                                 AS dvce_created_tstamp,
      collected_at                                                                                                      AS collector_tstamp,
      user_snowplow_domain_id,
      session_index,
      page_url,
      page_url_host_path,
      page_url_scheme,
      page_url_path,
      clean_url_path,
      page_url_fragment,
      page_url_query,
      {{ dbt_utils.generate_surrogate_key([
          'page_url',
          'app_id',
          'page_url_scheme'
          ]) }}                                                                                                         AS dim_behavior_website_page_sk,
      gitlab_standard_context                                                                                           AS gitlab_standard_context,
      gitlab_standard_environment                                                                                       AS gsc_environment,
      gitlab_standard_context['extra']::VARIANT                                                                         AS gsc_extra,
      gitlab_standard_namespace_id                                                                                      AS gsc_namespace_id,
      gitlab_standard_plan                                                                                              AS gsc_plan,
      google_analytics_client_id                                                                                        AS gsc_google_analytics_client_id,
      gitlab_standard_project_id                                                                                        AS gsc_project_id,
      gitlab_standard_source                                                                                            AS gsc_source,
      gitlab_standard_is_gitlab_team_member::VARCHAR                                                                    AS gsc_is_gitlab_team_member,
      gitlab_standard_feature_enabled_by_namespace_ids                                                                  AS gsc_feature_enabled_by_namespace_ids,
      os_name,
      os_timezone,
      os,
      os_manufacturer,
      {{ dbt_utils.generate_surrogate_key([
          'os_name',
          'os_timezone'
          ]) }}                                                                                                         AS dim_behavior_operating_system_sk,
      device_type,
      is_device_mobile,
      referrer_url_host,
      referrer_url_path,
      referrer_url_scheme,
      referrer_url_query,
      referrer_url_host_path,
      referrer_url,
      {{ dbt_utils.generate_surrogate_key([
          'referrer_url',
          'app_id',
          'referrer_url_scheme'
          ]) }}                                                                                                         AS dim_behavior_referrer_page_sk,
      user_city,
      user_country,
      user_region,
      user_region_name,
      user_timezone_name,
      {{ dbt_utils.generate_surrogate_key([
          'user_city',
          'user_country',
          'user_region',
          'user_timezone_name'
          ]) }}                                                                                                         AS dim_user_location_sk,
      -- Context flags
      has_performance_timing_context,
      has_web_page_context,
      COALESCE(CONTAINS(contexts, 'iglu:com.gitlab/ci_build_failed/'), FALSE)::BOOLEAN                                 AS has_ci_build_failed_context,
      COALESCE(CONTAINS(contexts, 'iglu:com.gitlab/wiki_page_context/'), FALSE)::BOOLEAN                               AS has_wiki_page_context,
      has_gitlab_standard_context,
      COALESCE(CONTAINS(contexts, 'iglu:com.gitlab/email_campaigns/'), FALSE)::BOOLEAN                                 AS has_email_campaigns_context,
      has_gitlab_service_ping_context,
      COALESCE(CONTAINS(contexts, 'iglu:com.gitlab/design_management_context/'), FALSE)::BOOLEAN                       AS has_design_management_context,
      COALESCE(CONTAINS(contexts, 'iglu:com.gitlab/customer_standard/'), FALSE)::BOOLEAN                               AS has_customer_standard_context,
      COALESCE(CONTAINS(contexts, 'iglu:com.gitlab/secure_scan/'), FALSE)::BOOLEAN                                     AS has_secure_scan_context,
      has_gitlab_experiment_context,
      COALESCE(CONTAINS(contexts, 'iglu:com.gitlab/subscription_auto_renew/'), FALSE)::BOOLEAN                         AS has_subscription_auto_renew_context,
      has_code_suggestions_context,
      has_ide_extension_version_context,
      {{ dbt_utils.generate_surrogate_key([
          'has_performance_timing_context',
          'has_web_page_context',
          'has_ci_build_failed_context',
          'has_wiki_page_context',
          'has_gitlab_standard_context',
          'has_email_campaigns_context',
          'has_gitlab_service_ping_context',
          'has_design_management_context',
          'has_customer_standard_context',
          'has_secure_scan_context',
          'has_gitlab_experiment_context',
          'has_subscription_auto_renew_context',
          'has_code_suggestions_context',
          'has_ide_extension_version_context'
          ]) }}                                                                                                         AS dim_behavior_contexts_sk,
      -- IDE Extension context fields
      ide_extension_version_context,
      ide_extension_version_extension_name                                                                              AS extension_name,
      ide_extension_version_extension_version                                                                           AS extension_version,
      ide_extension_version_ide_name                                                                                    AS ide_name,
      ide_extension_version_ide_vendor                                                                                  AS ide_vendor,
      ide_extension_version_ide_version                                                                                 AS ide_version,
      ide_extension_version_language_server_version                                                                     AS language_server_version,
      -- GitLab Experiment context fields
      gitlab_experiment_context,
      gitlab_experiment_experiment                                                                                      AS experiment_name,
      gitlab_experiment_key                                                                                             AS experiment_context_key,
      gitlab_experiment_variant                                                                                         AS experiment_variant,
      ARRAY_TO_STRING(gitlab_experiment_experiment_migration_keys::VARIANT,', ')                                        AS experiment_migration_keys,
      -- Code Suggestions context fields
      code_suggestions_context,
      model_engine,
      model_name,
      code_suggestions_context_prefix_length                                                                            AS prefix_length,
      code_suggestions_context_suffix_length                                                                            AS suffix_length,
      code_suggestions_context_language                                                                                 AS language,
      code_suggestions_context_user_agent                                                                               AS user_agent,
      product_delivery_type                                                                                             AS delivery_type,
      code_suggestions_context_api_status_code                                                                          AS api_status_code,
      code_suggestions_context_duo_namespace_ids                                                                        AS duo_namespace_ids,
      code_suggestions_context_saas_namespace_ids                                                                       AS saas_namespace_ids,
      namespace_ids,
      dim_instance_id                                                                                                   AS instance_id,
      host_name,
      code_suggestions_context_is_streaming                                                                             AS is_streaming,
      gitlab_global_user_id,
      code_suggestions_context_suggestion_source                                                                        AS suggestion_source,
      code_suggestions_context_is_invoked                                                                               AS is_invoked,
      code_suggestions_context_options_count                                                                            AS options_count,
      code_suggestions_context_accepted_option                                                                          AS accepted_option,
      code_suggestions_context_has_advanced_context                                                                     AS has_advanced_context,
      code_suggestions_context_is_direct_connection                                                                     AS is_direct_connection,
      -- GitLab Service Ping context fields
      gitlab_service_ping_context,
      gitlab_service_ping_event_name                                                                                    AS redis_event_name,
      gitlab_service_ping_key_path                                                                                      AS key_path,
      gitlab_service_ping_data_source                                                                                   AS data_source,
      -- Performance Timing context fields
      performance_timing_context,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_connect_end)))                    AS connect_end,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_connect_start)))                  AS connect_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_dom_complete)))                   AS dom_complete,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_dom_content_loaded_event_end)))   AS dom_content_loaded_event_end,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_dom_content_loaded_event_start))) AS dom_content_loaded_event_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_dom_interactive)))                AS dom_interactive,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_dom_loading)))                    AS dom_loading,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_domain_lookup_end)))              AS domain_lookup_end,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_domain_lookup_start)))            AS domain_lookup_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_fetch_start)))                    AS fetch_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_load_event_end)))                 AS load_event_end,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_load_event_start)))               AS load_event_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_navigation_start)))               AS navigation_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_redirect_end)))                   AS redirect_end,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_redirect_start)))                 AS redirect_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_request_start)))                  AS request_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_response_end)))                   AS response_end,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_response_start)))                 AS response_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_secure_connection_start)))        AS secure_connection_start,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_unload_event_end)))               AS unload_event_end,
      IFF(performance_timing_context IS NULL, NULL, ZEROIFNULL(DATE_PART(EPOCH_MILLISECOND, performance_timing_unload_event_start)))             AS unload_event_start,
      -- Additional GitLab Standard context fields
      instance_version                                                                                                  AS gsc_instance_version,
      gitlab_standard_correlation_id                                                                                    AS gsc_correlation_id,
      code_suggestions_context_total_context_size_bytes                                                                 AS total_context_size_bytes,
      code_suggestions_context_content_above_cursor_size_bytes                                                          AS content_above_cursor_size_bytes,
      code_suggestions_context_content_below_cursor_size_bytes                                                          AS content_below_cursor_size_bytes,
      code_suggestions_context_context_items                                                                            AS context_items,
      context_items_count,
      input_tokens,
      output_tokens,
      code_suggestions_context_context_tokens_sent                                                                      AS context_tokens_sent,
      code_suggestions_context_context_tokens_used                                                                      AS context_tokens_used,
      code_suggestions_context_debounce_interval                                                                        AS debounce_interval,
      gitlab_standard_interface                                                                                         AS interface,
      gitlab_standard_client_type                                                                                       AS client_type,
      gitlab_standard_client_name                                                                                       AS client_name,
      gitlab_standard_client_version                                                                                    AS client_version,
      gitlab_standard_feature_category                                                                                  AS feature_category,
      code_suggestions_context_region                                                                                   AS region,
      code_suggestions_context_resolution_strategies                                                                    AS resolution_strategies,
      gitlab_standard_total_tokens                                                                                      AS total_tokens,
      gitlab_standard_model_provider                                                                                    AS model_provider,
      feature_enablement_type,
      gitlab_standard_unique_instance_id                                                                                AS unique_instance_id,
      gitlab_standard_ultimate_parent_namespace_id::VARCHAR                                                             AS dim_ultimate_parent_namespace_id,
      gitlab_standard_user_type                                                                                         AS user_type,
      -- Additional fields from the macro
      gitlab_standard_extra_agent_name                                                                                  AS agent_name,
      gitlab_standard_extra_workflow_type                                                                               AS workflow_type,
      gitlab_standard_extra_workflow_id                                                                                 AS workflow_id,
      gitlab_standard_extra_input_tokens                                                                                AS prompt_input_tokens,
      gitlab_standard_extra_output_tokens                                                                               AS prompt_output_tokens,
      gitlab_standard_extra_total_tokens                                                                                AS prompt_total_tokens,
      gitlab_standard_extra_extra_ephemeral_5m_input_tokens                                                             AS ephemeral_5m_input_tokens,
      gitlab_standard_extra_extra_ephemeral_1h_input_tokens                                                             AS ephemeral_1h_input_tokens,
      gitlab_standard_extra_extra_cache_read                                                                            AS cache_read,
      gitlab_standard_extra_request_id                                                                                  AS request_id

  FROM source_events
  WHERE is_good_snowplow_record = TRUE

)

SELECT *
FROM transformed
