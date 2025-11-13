WITH source AS (

    SELECT *
    FROM {{ ref('gitlab_dotcom_ai_usage_events_dedupe_source') }}
    
), renamed AS (

    SELECT
      id::NUMBER                AS ai_usage_event_id,
      namespace_id::NUMBER      AS namespace_id,
      created_at::TIMESTAMP     AS created_at,
      organization_id::NUMBER   AS organization_id,
      timestamp::TIMESTAMP      AS event_at,
      event::NUMBER             AS ai_usage_event,
      user_id::NUMBER           AS user_id

    FROM source

)

SELECT *
FROM renamed
