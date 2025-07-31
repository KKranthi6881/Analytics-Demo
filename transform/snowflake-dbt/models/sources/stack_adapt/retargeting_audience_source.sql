{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'retargeting_audience') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS retargeting_audience_id,
    name::VARCHAR                             AS retargeting_audience_name,
    size::NUMBER                              AS retargeting_audience_size,
    active::BOOLEAN                           AS is_active,
    created_at::TIMESTAMP                     AS retargeting_audience_created_at,
    identifier::VARCHAR                       AS retargeting_audience_identifier,
    expandable::BOOLEAN                       AS is_expandable,
    advertiser_permission_restricted::BOOLEAN AS is_advertiser_permission_restricted,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed