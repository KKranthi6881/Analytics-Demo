{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','geolocation') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::VARCHAR                               AS geolocation_id,
    country::VARCHAR                          AS geolocation_country,
    dma::NUMBER                               AS geolocation_dma,
    name::VARCHAR                             AS geolocation_name,
    postal_code::VARCHAR                      AS geolocation_postal_code,
    region::VARCHAR                           AS geolocation_region,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed