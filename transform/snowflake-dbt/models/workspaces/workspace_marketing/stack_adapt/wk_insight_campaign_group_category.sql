WITH source AS (
  SELECT *
  FROM {{ ref('insight_campaign_group_category_source') }}
)

SELECT * FROM source