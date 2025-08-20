WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_retargeting_segment_source') }}
)

SELECT * FROM source