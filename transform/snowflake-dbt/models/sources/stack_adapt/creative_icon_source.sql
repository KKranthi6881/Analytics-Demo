{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'creative_icon') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY creative_id, id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    creative_id::NUMBER                       AS creative_id,
    id::NUMBER                                AS creative_icon_id,
    file_name::VARCHAR                        AS creative_icon_file_name,
    width::NUMBER                             AS creative_icon_width,
    url::VARCHAR                              AS creative_icon_url,
    height::NUMBER                            AS creative_icon_height,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed