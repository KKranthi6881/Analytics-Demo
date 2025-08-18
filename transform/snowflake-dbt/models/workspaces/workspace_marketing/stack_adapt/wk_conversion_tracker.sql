WITH source AS (
  SELECT *
  FROM {{ ref('conversion_tracker_source') }}
)

SELECT * FROM source