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

)

SELECT *
FROM renamed