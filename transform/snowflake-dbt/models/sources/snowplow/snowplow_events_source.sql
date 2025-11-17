{{ config(
    materialized = 'incremental',
    unique_key = ["event_id", "behavior_at"],
    tags=['product'],
    full_refresh= only_force_full_refresh(),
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

-- depends_on: {{ ref('snowplow_gitlab_context_columns') }}

WITH clean_events as (

    SELECT *
    FROM {{ ref('snowplow_event_counts') }}
    WHERE event_count = 1
    -- filters added to trigger pruning during table scan, buffer added because unloaded_at does not align with behavior_at
    AND {{ incremental_backfill_filter('last_uploaded_at','uploaded_at', buffer_duration=1) }}
),


filtered_source as (

    SELECT
      -- behavior_at defined here for valid incremental filtering
      snowplow_gitlab_good_events_source.* EXCLUDE(contexts),
      IFF(
        DATE_PART('year', TRY_CAST(derived_tstamp AS TIMESTAMP)) > 1970,
        derived_tstamp,
        collector_tstamp
        )::TIMESTAMP  AS behavior_at,
      TRY_PARSE_JSON(contexts)                                          AS contexts
    FROM {{ ref('snowplow_gitlab_good_events_source') }}
    INNER JOIN clean_events
      ON event_id = clean_events.clean_event_id
      AND uploaded_at = clean_events.last_uploaded_at
    WHERE {{ incremental_backfill_filter('behavior_at','behavior_at') }}
),

renaming AS (

    SELECT
      -- Most data types taken from https://docs.snowplow.io/docs/fundamentals/canonical-event/
      app_id::VARCHAR                                                                                        AS app_id,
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
      collector_tstamp::TIMESTAMP                                                                            AS collected_at,
      contexts::VARIANT                                                                                      AS contexts,
      doc_charset::VARCHAR                                                                                   AS doc_charset,
      TRY_TO_TIMESTAMP(derived_tstamp)                                                                       AS derived_at,
      behavior_at::TIMESTAMP                                                                                 AS behavior_at,
      TRY_TO_NUMERIC(doc_height)                                                                             AS doc_height,
      TRY_TO_NUMERIC(doc_width)                                                                              AS doc_width,
      domain_sessionid::VARCHAR                                                                              AS session_id,
      domain_sessionidx::INT                                                                                 AS session_index,
      domain_userid::VARCHAR                                                                                 AS user_snowplow_domain_id,
      dvce_created_tstamp::TIMESTAMP                                                                         AS device_created_at,
      dvce_ismobile::BOOLEAN                                                                                 AS is_device_mobile,
      dvce_screenheight::INT                                                                                 AS device_screen_height,
      dvce_screenwidth::INT                                                                                  AS device_screen_width,
      dvce_sent_tstamp::TIMESTAMP                                                                            AS device_sent_at,
      dvce_type::VARCHAR                                                                                     AS device_type,
      etl_tstamp::TIMESTAMP                                                                                  AS etl_at,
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
      se_value::FLOAT                                                                                        AS event_value,
      TRY_PARSE_JSON(unstruct_event)::VARIANT                                                                AS unstructured_event,
      user_fingerprint::INT                                                                                  AS user_fingerprint,
      useragent::VARCHAR                                                                                     AS user_agent,
      v_collector::VARCHAR                                                                                   AS collector_version,
      v_etl::VARCHAR                                                                                         AS etl_version,
      v_tracker::VARCHAR                                                                                     AS tracker_version,
      uploaded_at::TIMESTAMP                                                                                 AS uploaded_at,
      env_source::VARCHAR                                                                                    AS env_source,
    FROM filtered_source


),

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
      {{ snowplow_context_flattening() }},
      {{ unpack_unstructured_event('unstructured_event', change_form, 'change_form', 'change_form') }},
      {{ unpack_unstructured_event('unstructured_event', submit_form, 'submit_form', 'submit_form') }},
      {{ unpack_unstructured_event('unstructured_event', focus_form, 'focus_form', 'focus_form') }},
      {{ unpack_unstructured_event('unstructured_event', link_click, 'link_click', 'link_click') }},
      {{ unpack_unstructured_event('unstructured_event', track_timing, 'track_timing', 'track_timing') }}

    FROM renaming

),

derived_fields_base AS (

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
      LOWER(COALESCE(gitlab_standard_realm, code_suggestions_context_gitlab_realm))                                                                                    AS realm,
      -- need to coalesce with billing one once available 
      LOWER(gitlab_standard_deployment_type)                                                                                                                           AS deployment_type,
      ARRAY_SIZE(code_suggestions_context_context_items)                                                                                                               AS context_items_count,
      IFF(gitlab_standard_google_analytics_id = '',
          NULL,
          SPLIT_PART(gitlab_standard_google_analytics_id, '.', 3) || '.' || SPLIT_PART(gitlab_standard_google_analytics_id, '.', 4)
          )::VARCHAR                                                                                                                                                  AS google_analytics_client_id,
      COALESCE(
        IFF(code_suggestions_context_duo_namespace_ids = '[]', NULL, code_suggestions_context_duo_namespace_ids),
        IFF(code_suggestions_context_saas_namespace_ids = '[]', NULL, code_suggestions_context_saas_namespace_ids)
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
        )                                                                                                               AS os_timezone,
      IFF(device_type = 'Tablet' AND is_device_mobile::BOOLEAN = TRUE, FALSE, is_device_mobile::BOOLEAN)::BOOLEAN       AS is_device_mobile
    FROM context_flattening
),

derived_fields_calcs AS (

  SELECT
    derived_fields_base.*,
      CASE
        WHEN deployment_type = 'gitlab.com'
          OR realm = 'saas'
            THEN 'GitLab.com'
        WHEN deployment_type = 'dedicated' OR app_id LIKE '%_dedicated'
          THEN 'Dedicated'
        WHEN deployment_type = 'self-managed' OR app_id LIKE '%_sm'
          THEN 'Self-Managed'
      END                                                                                                               AS product_deployment_type,
      CASE 
        WHEN deployment_type IN ('dedicated', '.com')
          OR app_id LIKE '%_dedicated'
            OR realm IN ('saas')
          THEN 'SaaS'
        WHEN deployment_type = 'self-managed'
          OR app_id LIKE '%_sm'
            THEN 'Self-Managed'
      END                                                                                                               AS product_delivery_type,
      CASE
        WHEN LENGTH(unstructured_event) > 0 AND TRY_PARSE_JSON(unstructured_event) IS NULL
          THEN TRUE
        ELSE FALSE
      END                                                                                                               AS is_bad_unstructed_event,
      REGEXP_REPLACE(page_url, '^https?:\/\/')                                                                          AS page_url_host_path,
      REGEXP_REPLACE(referrer_url, '^https?:\/\/')                                                                      AS referrer_url_host_path,
     IFF(app_id IS NOT NULL
         AND derived_at IS NOT NULL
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
        AND IFF(event_name IN ('submit_form', 'focus_form', 'change_form') AND derived_at < '2021-05-26'
            , FALSE
            , TRUE)
        , TRUE
        , FALSE
        )                                                                                                                AS is_good_snowplow_record,
      CASE
        WHEN app_id = 'gitlab-staging' THEN TRUE
        WHEN LOWER(page_url) LIKE 'https://staging.gitlab.com/%' THEN TRUE
        WHEN LOWER(page_url) LIKE 'https://customers.stg.gitlab.com/%' THEN TRUE
        ELSE FALSE
      END                                                                                                                AS is_staging_event,
      {{dbt_utils.get_url_parameter(field='page_url_query', url_parameter='glm_source')}}                                AS glm_source,

      --web bot flag
      IFF((browser_name = 'Robot/Spider')
      OR (
         (
          LOWER(user_agent) LIKE '%bot%'
          OR LOWER(user_agent) LIKE '%crawl%'
          OR LOWER(user_agent) LIKE '%slurp%'
          OR LOWER(user_agent) LIKE '%spider%'
          OR LOWER(user_agent) LIKE '%archiv%'
          OR LOWER(user_agent) LIKE '%spinn%'
          OR LOWER(user_agent) LIKE '%sniff%'
          OR LOWER(user_agent) LIKE '%seo%'
          OR LOWER(user_agent) LIKE '%audit%'
          OR LOWER(user_agent) LIKE '%survey%'
          OR LOWER(user_agent) LIKE '%pingdom%'
          OR LOWER(user_agent) LIKE '%worm%'
          OR LOWER(user_agent) LIKE '%capture%'
          OR LOWER(user_agent) LIKE '%browsershots%'
          OR LOWER(user_agent) LIKE '%screenshots%'
          OR LOWER(user_agent) LIKE '%analyz%'
          OR LOWER(user_agent) LIKE '%index%'
          OR LOWER(user_agent) LIKE '%thumb%'
          OR LOWER(user_agent) LIKE '%check%'
          OR LOWER(user_agent) LIKE '%facebook%'
          OR LOWER(user_agent) LIKE '%phantomjs%'
          OR LOWER(user_agent) LIKE '%a_archiver%'
          OR LOWER(user_agent) LIKE '%facebookexternalhit%'
          OR LOWER(user_agent) LIKE '%bingpreview%'
          OR LOWER(user_agent) LIKE '%360user-agent%'
          OR LOWER(user_agent) LIKE '%semalt%'
        )
      )
      OR browser_type IN ('Bot/Crawler', 'Robot')
      , TRUE
      , FALSE
      )                                                                                                                  AS is_web_bot,
      CASE
      WHEN instance_version IS NOT NULL
        AND SPLIT_PART(instance_version, '.', 1) != ''
        AND SPLIT_PART(instance_version, '.', 2) != ''
        THEN SPLIT_PART(instance_version, '.', 1) || '.' || SPLIT_PART(instance_version, '.', 2)
    END                                                                                                                  AS major_minor_version,
    CASE
      WHEN instance_version IS NOT NULL
        AND SPLIT_PART(instance_version, '.', 1) != ''
        AND SPLIT_PART(instance_version, '.', 2) != ''
        AND TRY_CAST(SPLIT_PART(instance_version, '.', 1) AS NUMBER) IS NOT NULL
        AND TRY_CAST(SPLIT_PART(instance_version, '.', 2) AS NUMBER) IS NOT NULL
        THEN TRY_CAST(SPLIT_PART(instance_version, '.', 1) AS NUMBER) * 100
          + TRY_CAST(SPLIT_PART(instance_version, '.', 2) AS NUMBER)
    END                                                                                                                  AS major_minor_version_num,

    -- More information about this: https://internal.gitlab.com/handbook/enterprise-data/data-governance/data-guides/duo-analysis/#mapping-usage-to-installations
    CASE
      WHEN deployment_type = 'gitlab.com'
        OR realm = 'saas'
          THEN 'GitLab.com'
      WHEN deployment_type = 'dedicated' OR app_id LIKE '%_dedicated'
        THEN 'Dedicated'
      WHEN deployment_type = 'self-managed' OR app_id LIKE '%_sm'
        THEN 'Self-Managed'
    END                                                                                                                  AS deployment_type,
    CASE 
      WHEN deployment_type IN ('dedicated', '.com')
        OR app_id LIKE '%_dedicated'
          OR realm IN ('saas')
        THEN 'SaaS'
      WHEN deployment_type = 'self-managed'
        OR app_id LIKE '%_sm'
          THEN 'Self-Managed'
    END                                                                                                                 AS delivery_type,
    FROM derived_fields_base

)

SELECT *
FROM derived_fields_calcs
ORDER BY {{ config.get('cluster_by') | join(",") }}
