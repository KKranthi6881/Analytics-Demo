{{ config({
    "materialized":"incremental",
    "incremental_strategy":"delete+insert",
    "unique_key":"page_view_id",
    "on_schema_change":"sync_all_columns",
    "snowflake_warehouse": generate_warehouse_name('XL')
  })
}}

WITH source AS (
  SELECT *
  FROM {{ ref('snowplow_unnested_events') }}
  WHERE event_name IN ('page_ping', 'page_view')
    AND domain_sessionid IS NOT NULL
    AND domain_sessionidx IS NOT NULL
    AND domain_userid IS NOT NULL
    {% if is_incremental() %}
    AND derived_tstamp > DATEADD('day', -7, (SELECT MAX(max_tstamp) FROM {{ this }}))
    {% endif %}
    /*AND (br_family != 'Robot/Spider' OR br_family IS NULL)
    AND (
      NOT (
        LOWER(useragent) LIKE '%bot%'
        OR LOWER(useragent) LIKE '%crawl%'
        OR LOWER(useragent) LIKE '%slurp%'
        OR LOWER(useragent) LIKE '%spider%'
        OR LOWER(useragent) LIKE '%archiv%'
        OR LOWER(useragent) LIKE '%spinn%'
        OR LOWER(useragent) LIKE '%sniff%'
        OR LOWER(useragent) LIKE '%seo%'
        OR LOWER(useragent) LIKE '%audit%'
        OR LOWER(useragent) LIKE '%survey%'
        OR LOWER(useragent) LIKE '%pingdom%'
        OR LOWER(useragent) LIKE '%worm%'
        OR LOWER(useragent) LIKE '%capture%'
        OR LOWER(useragent) LIKE '%browsershots%'
        OR LOWER(useragent) LIKE '%screenshots%'
        OR LOWER(useragent) LIKE '%analyz%'
        OR LOWER(useragent) LIKE '%index%'
        OR LOWER(useragent) LIKE '%thumb%'
        OR LOWER(useragent) LIKE '%check%'
        OR LOWER(useragent) LIKE '%facebook%'
        OR LOWER(useragent) LIKE '%phantomjs%'
        OR LOWER(useragent) LIKE '%a_archiver%'
        OR LOWER(useragent) LIKE '%facebookexternalhit%'
        OR LOWER(useragent) LIKE '%bingpreview%'
        OR LOWER(useragent) LIKE '%360user-agent%'
        OR LOWER(useragent) LIKE '%semalt%'
      )
      OR useragent IS NULL
    )
    AND COALESCE(br_type, 'unknown') NOT IN ('Bot/Crawler', 'Robot')
    AND domain_userid IS NOT NULL
    AND domain_sessionidx > 0*/
),

filtered_events AS (

  SELECT * FROM source
  {% if is_incremental() %}
  WHERE derived_tstamp > DATEADD('day', -1, (SELECT MAX(max_tstamp) FROM {{ this }})) -- (SELECT MAX(max_tstamp) FROM {{ this }})
  {% endif %}
  


),

-- we need to grab all events for any session that has appeared
-- in order to correctly process the session index below
relevant_sessions AS (

  SELECT DISTINCT domain_sessionid
  FROM filtered_events
),

web_events AS (

  SELECT 
    source.*,
    FIRST_VALUE(IFF(event_name = 'page_view', source.network_userid, NULL) ) IGNORE NULLS OVER (PARTITION BY source.web_page_id ORDER BY source.derived_tstamp::TIMESTAMP ASC) AS user_snowplow_crossdomain_id,
    FIRST_VALUE(IFF(event_name = 'page_view', source.domain_sessionid, NULL) ) IGNORE NULLS OVER (PARTITION BY source.web_page_id ORDER BY source.derived_tstamp::TIMESTAMP ASC) AS session_id,
    FIRST_VALUE(IFF(event_name = 'page_view', source.domain_sessionidx, NULL) ) IGNORE NULLS OVER (PARTITION BY source.web_page_id ORDER BY source.derived_tstamp::TIMESTAMP ASC) AS session_index
  FROM source
  INNER JOIN relevant_sessions ON source.domain_sessionid = relevant_sessions.domain_sessionid

),

page_view_aggrigation AS (

SELECT
  domain_userid                                                            AS user_snowplow_domain_id,
  --network_userid                                                           AS user_snowplow_crossdomain_id,
  user_snowplow_crossdomain_id,
  session_id,
  session_index,
  --domain_sessionid                                                         AS session_id,
  --domain_sessionidx                                                        AS session_index,

  -- page
  page_urlhost || page_urlpath                                             AS page_url,
  page_urlscheme                                                           AS page_url_scheme,
  page_urlhost                                                             AS page_url_host,
  page_urlport                                                             AS page_url_port,
  page_urlpath                                                             AS page_url_path,
  page_urlquery                                                            AS page_url_query,
  page_urlfragment                                                         AS page_url_fragment,
  page_title,

  -- referer
  refr_urlhost || refr_urlpath                                             AS referer_url,
  refr_urlscheme                                                           AS referer_url_scheme,
  refr_urlhost                                                             AS referer_url_host,
  refr_urlport                                                             AS referer_url_port,
  refr_urlpath                                                             AS referer_url_path,
  refr_urlquery                                                            AS referer_url_query,
  refr_urlfragment                                                         AS referer_url_fragment,

  -- location
  geo_country,
  geo_region,
  geo_region_name,
  geo_city,
  geo_timezone, -- often null (use os_timezone instead)

  -- application
  app_id,
  br_family                                                                AS browser_name,
  br_name                                                                  AS browser_major_version,
  br_version                                                               AS browser_minor_version,
  os_family                                                                AS os,
  os_name,
  br_lang                                                                  AS browser_language,
  br_family,
  useragent,
  br_type,

  -- os
  os_manufacturer,
  os_timezone,

  -- device
  br_renderengine                                                          AS browser_engine,
  dvce_type                                                                AS device_type,
  dvce_ismobile                                                            AS device_is_mobile,
  glm_source,
  gsc_environment,
  gsc_extra,
  gsc_namespace_id,
  gsc_plan,
  gsc_google_analytics_client_id,
  gsc_project_id,
  gsc_pseudonymized_user_id,
  gsc_source,
  gsc_is_gitlab_team_member,
  page_referrer,
  page_url                                                                 AS page_url_original,
  --dvce_created_tstamp,

  web_page_id,
  MIN(derived_tstamp::TIMESTAMP)                                           AS min_derived_at,
  MAX(derived_tstamp::TIMESTAMP)                                           AS max_derived_at,
  SUM(IFF(event_name = 'page_view', 1, 0))                                 AS page_view_count,
  SUM(IFF(event_name = 'page_ping', 1, 0))                                 AS page_ping_count,
  page_ping_count * 30                                                     AS seconds_engaged,

  MAX(doc_width)                                                           AS max_document_width,
  MAX(doc_height)                                                          AS max_document_height,
  MAX(br_viewwidth)                                                        AS browser_view_width,
  MAX(br_viewheight)                                                       AS browser_view_height,
  LEAST(GREATEST(MIN(COALESCE(pp_xoffset_min, 0)), 0), MAX(doc_width))     AS hmin,
  LEAST(GREATEST(MAX(COALESCE(pp_xoffset_max, 0)), 0), MAX(doc_width))     AS hmax,
  LEAST(GREATEST(MIN(COALESCE(pp_yoffset_min, 0)), 0), MAX(doc_height))    AS vmin,
  LEAST(GREATEST(MAX(COALESCE(pp_yoffset_max, 0)), 0), MAX(doc_height))    AS vmax,

  ROUND(100 * (GREATEST(hmin, 0) / NULLIF(max_document_width::FLOAT, 0)))  AS relative_hmin,
  ROUND(100 * (
    LEAST(hmax + browser_view_width, max_document_width)
    / NULLIF(max_document_width::FLOAT, 0)
  ))                                                                       AS relative_hmax,
  ROUND(100 * (GREATEST(vmin, 0) / NULLIF(max_document_height::FLOAT, 0))) AS relative_vmin,
  ROUND(100 * (
    LEAST(vmax + browser_view_height, max_document_height)
    / NULLIF(max_document_height::FLOAT, 0)
  ))                                                                       AS relative_vmax,

  MIN(NULLIF(navigation_start, 0))                                         AS navigation_start,
  MIN(NULLIF(redirect_start, 0))                                           AS redirect_start,
  MIN(NULLIF(redirect_end, 0))                                             AS redirect_end,
  MIN(NULLIF(fetch_start, 0))                                              AS fetch_start,
  MIN(NULLIF(domain_lookup_start, 0))                                      AS domain_lookup_start,
  MIN(NULLIF(domain_lookup_end, 0))                                        AS domain_lookup_end,
  MIN(NULLIF(secure_connection_start, 0))                                  AS secure_connection_start,
  MIN(NULLIF(connect_start, 0))                                            AS connect_start,
  MIN(NULLIF(connect_end, 0))                                              AS connect_end,
  MIN(NULLIF(request_start, 0))                                            AS request_start,
  MIN(NULLIF(response_start, 0))                                           AS response_start,
  MIN(NULLIF(response_end, 0))                                             AS response_end,
  MIN(NULLIF(unload_event_start, 0))                                       AS unload_event_start,
  MIN(NULLIF(unload_event_end, 0))                                         AS unload_event_end,
  MIN(NULLIF(dom_loading, 0))                                              AS dom_loading,
  MIN(NULLIF(dom_interactive, 0))                                          AS dom_interactive,
  MIN(NULLIF(dom_content_loaded_event_start, 0))                           AS dom_content_loaded_event_start,
  MIN(NULLIF(dom_content_loaded_event_end, 0))                             AS dom_content_loaded_event_end,
  MIN(NULLIF(dom_complete, 0))                                             AS dom_complete,
  MIN(NULLIF(load_event_start, 0))                                         AS load_event_start,
  MIN(NULLIF(load_event_end, 0))                                           AS load_event_end,


  IFF(
    ((redirect_start IS NOT NULL) AND (redirect_end IS NOT NULL) AND (redirect_end >= redirect_start)),
    (redirect_end - redirect_start), NULL
  )                                                                        AS redirect_time_in_ms,

  IFF((
    (unload_event_start IS NOT NULL) AND (unload_event_end IS NOT NULL)
    AND (unload_event_end >= unload_event_start)
  ), (unload_event_end - unload_event_start
  ), NULL)                                                                 AS unload_time_in_ms,

  IFF(
    ((fetch_start IS NOT NULL) AND (domain_lookup_start IS NOT NULL) AND (domain_lookup_start >= fetch_start)),
    (domain_lookup_start - fetch_start), NULL
  )                                                                        AS app_cache_time_in_ms,

  IFF((
    (domain_lookup_start IS NOT NULL) AND (domain_lookup_end IS NOT NULL)
    AND (domain_lookup_end >= domain_lookup_start)
  ), (domain_lookup_end - domain_lookup_start
  ),
  NULL)                                                                    AS dns_time_in_ms,

  IFF(
    ((connect_start IS NOT NULL) AND (connect_end IS NOT NULL) AND (connect_end >= connect_start)),
    (connect_end - connect_start), NULL
  )                                                                        AS tcp_time_in_ms,

  IFF(
    ((request_start IS NOT NULL) AND (response_start IS NOT NULL) AND (response_start >= request_start)),
    (response_start - request_start), NULL
  )                                                                        AS request_time_in_ms,

  IFF(
    ((response_start IS NOT NULL) AND (response_end IS NOT NULL) AND (response_end >= response_start)),
    (response_end - response_start), NULL
  )                                                                        AS response_time_in_ms,

  IFF(
    ((dom_loading IS NOT NULL) AND (dom_complete IS NOT NULL) AND (dom_complete >= dom_loading)),
    (dom_complete - dom_loading), NULL
  )                                                                        AS processing_time_in_ms,

  IFF(
    ((dom_loading IS NOT NULL) AND (dom_interactive IS NOT NULL) AND (dom_interactive >= dom_loading)),
    (dom_interactive - dom_loading), NULL
  )                                                                        AS dom_loading_to_interactive_time_in_ms,

  IFF(
    ((dom_interactive IS NOT NULL) AND (dom_complete IS NOT NULL) AND (dom_complete >= dom_interactive)),
    (dom_complete - dom_interactive), NULL
  )                                                                        AS dom_interactive_to_complete_time_in_ms,

  IFF(
    ((load_event_start IS NOT NULL) AND (load_event_end IS NOT NULL) AND (load_event_end >= load_event_start)),
    (load_event_end - load_event_start), NULL
  )                                                                        AS onload_time_in_ms,

  IFF(
    ((navigation_start IS NOT NULL) AND (load_event_end IS NOT NULL) AND (load_event_end >= navigation_start)),
    (load_event_end - navigation_start), NULL
  )                                                                        AS total_time_in_ms

FROM web_events
GROUP BY ALL
HAVING page_view_count > 0

),

session_index AS (

SELECT
  *,
  ROW_NUMBER() OVER (PARTITION BY user_snowplow_domain_id ORDER BY min_derived_at) AS page_view_index,
  ROW_NUMBER() OVER (PARTITION BY session_id ORDER BY min_derived_at)              AS page_view_in_session_index,
  COUNT(*) OVER (PARTITION BY session_id)                                               AS max_session_page_view_index,

  IFF(max_session_page_view_index = page_view_in_session_index, 1, 0)            AS last_page_view_in_session,

  min_derived_at                                                                        AS page_view_start,
  max_derived_at                                                                        AS page_view_end,
  CASE
    WHEN seconds_engaged BETWEEN 0 AND 9 THEN '0s to 9s'
    WHEN seconds_engaged BETWEEN 10 AND 29 THEN '10s to 29s'
    WHEN seconds_engaged BETWEEN 30 AND 59 THEN '30s to 59s'
    WHEN seconds_engaged > 59 THEN '60s or more'
  END                                                                                   AS seconds_engaged_tier,

  hmax                                                                                  AS horizontal_pixels_scrolled,
  vmax                                                                                  AS vertical_pixels_scrolled,

  relative_hmax                                                                         AS horizontal_percentage_scrolled,
  relative_vmax                                                                         AS vertical_percentage_scrolled,

  CASE
    WHEN relative_vmax BETWEEN 0 AND 24 THEN '0% to 24%'
    WHEN relative_vmax BETWEEN 25 AND 49 THEN '25% to 49%'
    WHEN relative_vmax BETWEEN 50 AND 74 THEN '50% to 74%'
    WHEN relative_vmax BETWEEN 75 AND 100 THEN '75% to 100%'
  END                                                                                   AS vertical_percentage_scrolled_tier,

  IFF(seconds_engaged >= 30 AND relative_vmax >= 25, TRUE, FALSE)                       AS was_user_engaged

FROM page_view_aggrigation
WHERE (br_family != 'Robot/Spider' OR br_family IS NULL)
  AND (
    NOT (
      LOWER(useragent) LIKE '%bot%'
      OR LOWER(useragent) LIKE '%crawl%'
      OR LOWER(useragent) LIKE '%slurp%'
      OR LOWER(useragent) LIKE '%spider%'
      OR LOWER(useragent) LIKE '%archiv%'
      OR LOWER(useragent) LIKE '%spinn%'
      OR LOWER(useragent) LIKE '%sniff%'
      OR LOWER(useragent) LIKE '%seo%'
      OR LOWER(useragent) LIKE '%audit%'
      OR LOWER(useragent) LIKE '%survey%'
      OR LOWER(useragent) LIKE '%pingdom%'
      OR LOWER(useragent) LIKE '%worm%'
      OR LOWER(useragent) LIKE '%capture%'
      OR LOWER(useragent) LIKE '%browsershots%'
      OR LOWER(useragent) LIKE '%screenshots%'
      OR LOWER(useragent) LIKE '%analyz%'
      OR LOWER(useragent) LIKE '%index%'
      OR LOWER(useragent) LIKE '%thumb%'
      OR LOWER(useragent) LIKE '%check%'
      OR LOWER(useragent) LIKE '%facebook%'
      OR LOWER(useragent) LIKE '%phantomjs%'
      OR LOWER(useragent) LIKE '%a_archiver%'
      OR LOWER(useragent) LIKE '%facebookexternalhit%'
      OR LOWER(useragent) LIKE '%bingpreview%'
      OR LOWER(useragent) LIKE '%360user-agent%'
      OR LOWER(useragent) LIKE '%semalt%'
    )
    OR useragent IS NULL
  )
  AND COALESCE(br_type, 'unknown') NOT IN ('Bot/Crawler', 'Robot')
  AND user_snowplow_domain_id IS NOT NULL
  AND session_index > 0

)

SELECT
  user_snowplow_domain_id,
  user_snowplow_crossdomain_id,
  min_derived_at       AS min_tstamp,
  max_derived_at       AS max_tstamp,
  session_id,
  session_index,
  web_page_id          AS page_view_id,
  page_view_index,
  page_view_in_session_index,
  max_session_page_view_index,
  page_view_start,
  page_view_end,
  seconds_engaged      AS time_engaged_in_s,
  seconds_engaged_tier AS time_engaged_in_s_tier,
  horizontal_pixels_scrolled,
  vertical_pixels_scrolled,
  horizontal_percentage_scrolled,
  vertical_percentage_scrolled,
  vertical_percentage_scrolled_tier,
  was_user_engaged     AS user_engaged,
  page_url,
  page_url_scheme,
  page_url_host,
  page_url_port,
  page_url_path,
  page_url_query,
  page_url_fragment,
  page_title,
  max_document_width   AS page_width,
  max_document_height  AS page_height,
  referer_url,
  referer_url_scheme,
  referer_url_host,
  referer_url_port,
  referer_url_path,
  referer_url_query,
  referer_url_fragment,
  geo_country,
  geo_region,
  geo_region_name,
  geo_city,
  geo_timezone,
  app_id,
  browser_name,
  browser_major_version,
  browser_minor_version,
  os,
  os_name,
  browser_view_width   AS browser_window_width,
  browser_view_height  AS browser_window_height,
  browser_language,
  os_manufacturer,
  os_timezone,
  NULL AS redirect_time_in_ms,
  NULL AS unload_time_in_ms,
  NULL AS app_cache_time_in_ms,
  NULL AS dns_time_in_ms,
  NULL AS tcp_time_in_ms,
  NULL AS request_time_in_ms,
  NULL AS response_time_in_ms,
  NULL AS processing_time_in_ms,
  NULL AS dom_loading_to_interactive_time_in_ms,
  NULL AS dom_interactive_to_complete_time_in_ms,
  NULL AS onload_time_in_ms,
  NULL AS total_time_in_ms,
  browser_engine,
  device_type,
  device_is_mobile,
  glm_source,
  gsc_environment,
  gsc_extra,
  gsc_namespace_id,
  gsc_plan,
  gsc_google_analytics_client_id,
  gsc_project_id,
  gsc_pseudonymized_user_id,
  gsc_source,
  gsc_is_gitlab_team_member,
  page_referrer,
  page_url_original,
  last_page_view_in_session
FROM session_index
