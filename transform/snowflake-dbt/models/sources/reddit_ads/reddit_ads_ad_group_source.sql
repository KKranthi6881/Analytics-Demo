{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('reddit_ads','ad_group') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY account_id, id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    account_id::VARCHAR                       AS ad_group_account_id,
    id::VARCHAR                               AS ad_group_id,
    bid_strategy::VARCHAR                     AS ad_group_bid_strategy,
    bid_value::NUMBER                         AS ad_group_bid_value,
    campaign_id::VARCHAR                      AS ad_group_campaign_id,
    configured_status::VARCHAR                AS ad_group_configured_status,
    effective_status::VARCHAR                 AS ad_group_effective_status,
    end_time::TIMESTAMP                       AS ad_group_end_time,
    goal_type::VARCHAR                        AS ad_group_goal_type,
    goal_value::NUMBER                        AS ad_group_goal_value,
    is_processing::BOOLEAN                    AS is_ad_group_processing,
    name::VARCHAR                             AS ad_group_name,
    optimization_strategy_type::VARCHAR       AS ad_group_optimization_strategy_type,
    start_time::TIMESTAMP                     AS ad_group_start_time,
    expand_targeting::BOOLEAN                 AS ad_group_expand_targeting,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed