WITH source AS (
  SELECT *
  FROM {{ ref('creative_display_js_source') }}
)

SELECT * FROM source