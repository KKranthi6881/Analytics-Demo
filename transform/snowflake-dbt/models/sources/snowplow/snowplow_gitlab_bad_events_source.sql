{{ config(
    warehouse = 'lab_transforming_xl'
) }}

WITH source as (

    SELECT *
    FROM {{ source('gitlab_snowplow', 'bad_events') }}

)

SELECT *
FROM source
