{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'group_all_campaign') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY campaign_group_id, campaign_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    campaign_group_id::NUMBER                 AS campaign_group_id,
    campaign_id::NUMBER                       AS campaign_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed