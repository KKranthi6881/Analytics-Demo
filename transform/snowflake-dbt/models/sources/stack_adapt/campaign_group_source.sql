WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'campaign_group') }}

), renamed AS (

    SELECT
      id                     AS campaign_group_id,
      name                   AS campaign_group_name,
      advertiser_id          AS advertiser_id,
      status_description     AS status_description,
      status_code            AS status_code,
      black_list_options     AS black_list_options,
      pace_evenly            AS pace_evenly,
      purchase_order_number  AS purchase_order_number,
      budget                 AS budget,
      start_date             AS start_date,
      end_date               AS end_date,
      state                  AS state,
      _fivetran_deleted      AS fivetran_deleted,
      _fivetran_synced       AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed