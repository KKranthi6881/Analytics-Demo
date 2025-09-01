WITH source AS (
  SELECT *
  FROM {{ ref('audience_source') }}
)

SELECT * FROM source