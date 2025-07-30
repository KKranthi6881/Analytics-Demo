WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'campaign_conversion_tracker') }}

), renamed AS (

    SELECT
      campaign_id            AS campaign_id,
      conversion_tracker_id  AS conversion_tracker_id,
      _fivetran_deleted      AS fivetran_deleted,
      _fivetran_synced       AS fivetran_synced
    FROM source

)

SELECT *
FROM renamed
