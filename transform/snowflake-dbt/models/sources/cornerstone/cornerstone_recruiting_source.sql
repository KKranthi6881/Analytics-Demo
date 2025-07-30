{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','recruiting') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY ats_req_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    ats_req_id::NUMBER                        AS recruiting_request_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    ats_req_primary_owner_id::NUMBER          AS recruiting_primary_owner_id,
    ats_req_request_creator_id::NUMBER        AS recruiting_request_creator_id,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed