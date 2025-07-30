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

)

SELECT *
FROM renamed
