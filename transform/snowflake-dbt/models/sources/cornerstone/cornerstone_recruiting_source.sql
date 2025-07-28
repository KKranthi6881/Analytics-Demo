{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','recruiting')
  QUALIFY ROW_NUMBER() OVER (PARTITION BY ats_req_id ORDER BY _fivetran_synced DESC) = 1
  }}
),

renamed AS (
  SELECT
    ats_req_id::NUMBER                        AS ats_req_id,
    _fivetran_deleted::BOOLEAN                AS _fivetran_deleted,
    ats_req_primary_owner_id::NUMBER          AS ats_req_primary_owner_id,
    ats_req_request_creator_id::NUMBER        AS ats_req_request_creator_id,
    _fivetran_synced::TIMESTAMP               AS _fivetran_synced
  FROM source
)

SELECT * FROM renamed