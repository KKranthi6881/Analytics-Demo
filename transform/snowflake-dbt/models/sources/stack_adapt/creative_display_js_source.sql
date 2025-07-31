{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'creative_display_js') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY creative_id, index ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    creative_id::NUMBER                       AS creative_id,
    index::NUMBER                             AS creative_display_js_index,
    is_expandable::BOOLEAN                    AS is_expandable,
    js_code_macro::VARCHAR                    AS creative_display_js_code_macro,
    js_code::VARCHAR                          AS creative_display_js_code,
    width::NUMBER                             AS creative_display_js_width,
    height::NUMBER                            AS creative_display_js_height,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed