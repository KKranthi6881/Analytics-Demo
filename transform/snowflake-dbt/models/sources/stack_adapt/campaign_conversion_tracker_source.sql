{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'campaign_conversion_tracker') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY campaign_id, conversion_tracker_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    campaign_id::NUMBER                       AS campaign_id,
    conversion_tracker_id::NUMBER             AS conversion_tracker_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed