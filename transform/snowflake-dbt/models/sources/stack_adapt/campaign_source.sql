{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'campaign') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS campaign_id,
    uk_county_options::VARCHAR                AS campaign_uk_county_options,
    weekday_percents::VARCHAR                 AS campaign_weekday_percents,
    us_state_options::VARCHAR                 AS campaign_us_state_options,
    custom_segments_ids::VARCHAR              AS campaign_custom_segments_ids,
    weekday_budgets::VARCHAR                  AS campaign_weekday_budgets,
    supply_type_options::VARCHAR              AS campaign_supply_type_options,
    country_options::VARCHAR                  AS campaign_country_options,
    canada_province_options::VARCHAR          AS campaign_canada_province_options,
    category_options::VARCHAR                 AS campaign_category_options,
    device_type_options::VARCHAR              AS campaign_device_type_options,
    other_state_options::VARCHAR              AS campaign_other_state_options,
    demo_and_interests_ids::VARCHAR           AS campaign_demo_and_interests_ids,
    custom_segments_list::VARCHAR             AS campaign_custom_segments_list,
    domain_options::VARCHAR                   AS campaign_domain_options,
    language_options::VARCHAR                 AS campaign_language_options,
    third_party_segments::VARCHAR             AS campaign_third_party_segments,
    demo_and_interests_list::VARCHAR          AS campaign_demo_and_interests_list,
    advertiser_id::NUMBER                     AS advertiser_id,
    line_item_id::NUMBER                      AS line_item_id,
    optimize_value::FLOAT                     AS campaign_optimize_value,
    bid_type::VARCHAR                         AS campaign_bid_type,
    optimize_type::VARCHAR                    AS campaign_optimize_type,
    state::VARCHAR                            AS campaign_state,
    budget::FLOAT                             AS campaign_budget,
    status_description::VARCHAR               AS campaign_status_description,
    bid_amount_total::FLOAT                   AS campaign_bid_amount_total,
    name::VARCHAR                             AS campaign_name,
    freq_cap_time::VARCHAR                    AS campaign_freq_cap_time,
    weekday_enabled::BOOLEAN                  AS is_weekday_enabled,
    start_date::TIMESTAMP                     AS campaign_start_date,
    end_date::TIMESTAMP                       AS campaign_end_date,
    status_code::NUMBER                       AS campaign_status_code,
    is_deal_id_strict::BOOLEAN                AS is_deal_id_strict,
    freq_cap_limit::NUMBER                    AS campaign_freq_cap_limit,
    domain_action::VARCHAR                    AS campaign_domain_action,
    use_dma::BOOLEAN                          AS is_use_dma,
    engagement_tracking_type::VARCHAR         AS campaign_engagement_tracking_type,
    pace_evenly::BOOLEAN                      AS is_pace_evenly,
    day_part_enabled::BOOLEAN                 AS is_day_part_enabled,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed