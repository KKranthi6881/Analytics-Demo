{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'deal_group_supported_channel') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY deal_group_id, supported_channel_type ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    deal_group_id::NUMBER                     AS deal_group_id,
    supported_channel_type::VARCHAR           AS deal_group_supported_channel_type,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed