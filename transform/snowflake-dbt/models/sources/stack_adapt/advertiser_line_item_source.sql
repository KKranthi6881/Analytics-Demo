WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'advertiser_line_item') }}

), renamed AS (

    SELECT
      advertiser_id      AS advertiser_id,
      line_item_id       AS line_item_id,
      _fivetran_deleted  AS fivetran_deleted,
      _fivetran_synced   AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY advertiser_id, line_item_id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed