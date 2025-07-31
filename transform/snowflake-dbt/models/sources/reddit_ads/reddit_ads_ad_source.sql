{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','ad') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::VARCHAR                               AS ad_id,
    account_id::VARCHAR                       AS ad_account_id,
    ad_group_id::VARCHAR                      AS ad_group_id,
    campaign_id::VARCHAR                      AS ad_campaign_id,
    click_url::VARCHAR                        AS ad_click_url,
    configured_status::VARCHAR                AS ad_configured_status,
    effective_status::VARCHAR                 AS ad_effective_status,
    is_processing::BOOLEAN                    AS is_ad_processing,
    name::VARCHAR                             AS ad_name,
    post_id::VARCHAR                          AS ad_post_id,
    post_url::VARCHAR                         AS ad_post_url,
    preview_expiry::VARCHAR                   AS ad_preview_expiry,
    preview_url::VARCHAR                      AS ad_preview_url,
    rejection_reason::VARCHAR                 AS ad_rejection_reason,
    search_term::VARCHAR                      AS ad_search_term,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed