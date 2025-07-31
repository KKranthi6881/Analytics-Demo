{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','targeting_device') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS targeting_device_fivetran_id,
    ad_group_id::VARCHAR                      AS targeting_device_ad_group_id,
    label_map::VARIANT                        AS targeting_device_label_map,
    max_version::VARCHAR                      AS targeting_device_max_version,
    min_version::VARCHAR                      AS targeting_device_min_version,
    os::VARCHAR                               AS targeting_device_os,
    type::VARCHAR                             AS targeting_device_type,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed