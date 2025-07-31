WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'deal_group') }}

), renamed AS (

    SELECT
      id                    AS deal_group_id,
      name                  AS deal_group_name,
      description           AS description,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed