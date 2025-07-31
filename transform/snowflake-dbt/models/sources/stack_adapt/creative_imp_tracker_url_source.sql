WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'creative_imp_tracker_url') }}

), renamed AS (

    SELECT
      creative_id           AS creative_id,
      imp_tracker_url       AS imp_tracker_url,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY creative_id, imp_tracker_url ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed