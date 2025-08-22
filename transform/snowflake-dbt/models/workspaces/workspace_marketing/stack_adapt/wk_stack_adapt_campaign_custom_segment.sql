WITH source AS (
  SELECT *
  FROM {{ ref('campaign_custom_segment_source') }}
)

SELECT * FROM source