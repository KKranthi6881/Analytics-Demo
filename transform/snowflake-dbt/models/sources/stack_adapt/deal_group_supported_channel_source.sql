WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'deal_group_supported_channel') }}

), renamed AS (

    SELECT
      deal_group_id         AS deal_group_id,
      supported_channel_type AS supported_channel_type,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY deal_group_id, supported_channel_type ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed