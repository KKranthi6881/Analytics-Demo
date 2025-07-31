{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','targeting_interest') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY ad_group_id, interest_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    ad_group_id::VARCHAR                      AS targeting_interest_ad_group_id,
    interest_id::VARCHAR                      AS targeting_interest_id,
    excluded::BOOLEAN                         AS is_targeting_interest_excluded,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed