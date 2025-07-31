{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','custom_audience_history') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::VARCHAR                               AS custom_audience_id,
    account_id::VARCHAR                       AS custom_audience_account_id,
    created_at::TIMESTAMP                     AS custom_audience_created_at,
    customer_list_config_external_id::VARCHAR AS custom_audience_customer_list_config_external_id,
    customer_list_config_origin::VARCHAR      AS custom_audience_customer_list_config_origin,
    engagement_audience_configlookback_window_days::NUMBER AS custom_audience_engagement_lookback_window_days,
    lookalike_configsource_audience_id::VARCHAR AS custom_audience_lookalike_source_audience_id,
    name::VARCHAR                             AS custom_audience_name,
    pixel_audience_configlookback_window_days::VARCHAR AS custom_audience_pixel_lookback_window_days,
    size_range_lower::NUMBER                  AS custom_audience_size_range_lower,
    size_range_upper::NUMBER                  AS custom_audience_size_range_upper,
    status::VARCHAR                           AS custom_audience_status,
    type::VARCHAR                             AS custom_audience_type,
    updated_at::TIMESTAMP                     AS custom_audience_updated_at,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed