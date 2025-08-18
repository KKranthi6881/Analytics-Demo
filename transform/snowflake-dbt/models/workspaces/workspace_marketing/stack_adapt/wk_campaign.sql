WITH source AS (
  SELECT *
  FROM {{ ref('campaign_source') }}
)

SELECT * FROM source