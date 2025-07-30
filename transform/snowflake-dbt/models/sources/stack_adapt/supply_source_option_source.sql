WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'supply_source_option') }}

), renamed AS (

    SELECT
      id                    AS supply_source_option_id,
      name                  AS name,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source

)

SELECT *
FROM renamed
