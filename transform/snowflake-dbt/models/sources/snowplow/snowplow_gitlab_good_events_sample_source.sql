{{ config(
    snowflake_warehouse=generate_warehouse_name('XL')
) }}

WITH source AS (

  SELECT
    {{ dbt_utils.star(from=source('gitlab_snowplow', 'events_sample'), except=['geo_zipcode', 'geo_latitude', 'geo_longitude', 'user_ipaddress']) }},
    'prod' AS env_source,
    CASE
      WHEN LOWER(page_url) LIKE 'https://staging.gitlab.com/%' THEN TRUE
      WHEN LOWER(page_url) LIKE 'https://customers.stg.gitlab.com/%' THEN TRUE
      WHEN app_id ILIKE '%staging%' THEN TRUE
      ELSE FALSE
    END AS is_staging_event
  FROM {{ source('gitlab_snowplow', 'events_sample') }}

)

SELECT *
FROM source
