WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'stats_delivery_conversion_tracker') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    advertiser_id::NUMBER                     AS advertiser_id,
    campaign_id::NUMBER                       AS campaign_id,
    line_item_id::NUMBER                      AS line_item_id,
    ctr::FLOAT                                AS stats_ctr,
    ecpm::FLOAT                               AS stats_ecpm,
    ecpc::FLOAT                               AS stats_ecpc,
    date::DATE                                AS stats_date,
    imp::NUMBER                               AS stats_imp,
    cost::FLOAT                               AS stats_cost,
    conv::NUMBER                              AS stats_conv,
    click::NUMBER                             AS stats_click,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed