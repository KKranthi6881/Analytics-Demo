{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','targeting_custom_audience') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY ad_group_id, custom_audience_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    ad_group_id::VARCHAR                      AS targeting_custom_audience_ad_group_id,
    custom_audience_id::VARCHAR               AS targeting_custom_audience_id,
    excluded::BOOLEAN                         AS is_targeting_custom_audience_excluded,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed