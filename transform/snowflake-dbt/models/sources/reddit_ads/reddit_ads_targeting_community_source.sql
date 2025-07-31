{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','targeting_community') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY ad_group_id, community_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    ad_group_id::VARCHAR                      AS targeting_community_ad_group_id,
    community_id::VARCHAR                     AS targeting_community_id,
    excluded::BOOLEAN                         AS is_targeting_community_excluded,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed