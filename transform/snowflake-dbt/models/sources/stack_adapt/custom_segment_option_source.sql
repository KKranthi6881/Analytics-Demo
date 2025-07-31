{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'custom_segment_option') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY identifier, name ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    identifier::VARCHAR                       AS custom_segment_option_identifier,
    name::VARCHAR                             AS custom_segment_option_name,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed