WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'stats_delivery_campaign_group') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    campaign_group_id::NUMBER                 AS campaign_group_id,
    ctr::FLOAT                                AS stats_ctr,
    ecpm::FLOAT                               AS stats_ecpm,
    ecpc::FLOAT                               AS stats_ecpc,
    end_date::DATE                            AS stats_end_date,
    imp::NUMBER                               AS stats_imp,
    cost::FLOAT                               AS stats_cost,
    start_date::DATE                          AS stats_start_date,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed