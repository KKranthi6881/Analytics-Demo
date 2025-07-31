WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'supply_source_option') }}

), renamed AS (

    SELECT
      id                    AS supply_source_option_id,
      name                  AS supply_source_option_name,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed
