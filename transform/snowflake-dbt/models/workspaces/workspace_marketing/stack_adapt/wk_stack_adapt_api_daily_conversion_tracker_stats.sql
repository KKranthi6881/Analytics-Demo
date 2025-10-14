WITH source AS (
  SELECT *
  FROM {{ ref('daily_conversion_tracker_stats_source') }}
)

SELECT * FROM source