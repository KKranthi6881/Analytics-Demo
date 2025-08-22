WITH source AS (
  SELECT *
  FROM {{ ref('group_all_campaign_source') }}
)

SELECT * FROM source