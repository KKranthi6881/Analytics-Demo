WITH source AS (
  SELECT *
  FROM {{ ref('campaign_group_source') }}
)

SELECT * FROM source