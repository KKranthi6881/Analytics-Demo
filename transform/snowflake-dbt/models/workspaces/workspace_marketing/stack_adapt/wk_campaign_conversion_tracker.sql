WITH source AS (
  SELECT *
  FROM {{ ref('campaign_conversion_tracker_source') }}
)

SELECT * FROM source