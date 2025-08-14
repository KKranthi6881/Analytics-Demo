{{ config(
    snowflake_warehouse=generate_warehouse_name('XL')
) }}

WITH source AS (

  SELECT
    {{ dbt_utils.star(from=source('gitlab_snowplow', 'events_sample'), except=['geo_zipcode', 'geo_latitude', 'geo_longitude', 'user_ipaddress']) }},
    'prod' AS env_source -- sample data doesn't include staging environment
  FROM {{ source('gitlab_snowplow', 'events_sample') }}

)

SELECT *
FROM source
