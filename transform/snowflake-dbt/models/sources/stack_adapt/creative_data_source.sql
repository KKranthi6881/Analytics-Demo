{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'creative_data') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS creative_data_id,
    creative_id::NUMBER                       AS creative_id,
    file_name::VARCHAR                        AS creative_data_file_name,
    width::NUMBER                             AS creative_data_width,
    url::VARCHAR                              AS creative_data_url,
    height::NUMBER                            AS creative_data_height,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed