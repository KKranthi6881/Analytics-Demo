{{ config(
    snowflake_warehouse=generate_warehouse_name('XL')
) }}

WITH source AS (

  SELECT
    {{ dbt_utils.star(from=source('gitlab_snowplow', 'events_sample'), except=['geo_zipcode', 'geo_latitude', 'geo_longitude', 'user_ipaddress']) }},
    NULL AS env_source,
    NULL::BOOLEAN AS is_staging_event
  FROM {{ source('gitlab_snowplow', 'events_sample') }}

)

SELECT *
FROM source
