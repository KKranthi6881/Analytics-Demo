{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','interest') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::VARCHAR                               AS interest_id,
    category::VARCHAR                         AS interest_category,
    name::VARCHAR                             AS interest_name,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed