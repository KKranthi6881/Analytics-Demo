WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_retargeting_segment_source') }}
)

SELECT * FROM source