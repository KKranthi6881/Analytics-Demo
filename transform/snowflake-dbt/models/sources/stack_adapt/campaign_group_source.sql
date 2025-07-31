{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'campaign_group') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS campaign_group_id,
    name::VARCHAR                             AS campaign_group_name,
    advertiser_id::NUMBER                     AS advertiser_id,
    status_description::VARCHAR               AS campaign_group_status_description,
    status_code::NUMBER                       AS campaign_group_status_code,
    black_list_options::VARCHAR               AS campaign_group_black_list_options,
    pace_evenly::BOOLEAN                      AS is_pace_evenly,
    purchase_order_number::VARCHAR            AS campaign_group_purchase_order_number,
    budget::FLOAT                             AS campaign_group_budget,
    start_date::TIMESTAMP                     AS campaign_group_start_date,
    end_date::TIMESTAMP                       AS campaign_group_end_date,
    state::VARCHAR                            AS campaign_group_state,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed