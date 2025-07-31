{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'creative_imp_tracker_url') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY creative_id, imp_tracker_url ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    creative_id::NUMBER                       AS creative_id,
    imp_tracker_url::VARCHAR                  AS creative_imp_tracker_url,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed