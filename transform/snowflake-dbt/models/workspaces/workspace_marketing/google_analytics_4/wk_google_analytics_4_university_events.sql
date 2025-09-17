{{ config({
    "materialized": "view",
    })
}}

SELECT *
FROM {{ ref('google_analytics_4_university_events_source') }}
