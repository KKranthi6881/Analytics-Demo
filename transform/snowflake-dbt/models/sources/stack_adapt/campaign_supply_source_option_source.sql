{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'campaign_supply_source_option') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY campaign_id, supply_source_option_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    campaign_id::NUMBER                       AS campaign_id,
    supply_source_option_id::NUMBER           AS supply_source_option_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed