{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'advertiser_line_item') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY advertiser_id, line_item_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    advertiser_id::NUMBER                     AS advertiser_id,
    line_item_id::NUMBER                      AS line_item_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed