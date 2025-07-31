WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'campaign_custom_segment') }}

), renamed AS (

    SELECT
      campaign_id       AS campaign_id,
      custom_segment_id AS custom_segment_id,
      _fivetran_deleted AS fivetran_deleted,
      _fivetran_synced  AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY campaign_id, custom_segment_id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed