WITH source AS (
  SELECT *
  FROM {{ ref('creative_imp_tracker_url_source') }}
)

SELECT * FROM source