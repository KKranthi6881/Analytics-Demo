{{config(
    materialized='view',
    tags=['product']
  )
}}


WITH source AS (

  SELECT *
  FROM {{ ref('prep_snowplow_unnested_events_all') }}

),

final AS (

  SELECT *
  FROM source
  WHERE behavior_at > DATEADD('day', -30, CURRENT_DATE())

)

SELECT *
FROM final
