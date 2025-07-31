WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'audience') }}

), renamed AS (

    SELECT
      id                                AS audience_id,
      name                              AS audience_name,
      size                              AS audience_size,
      active                            AS active,
      created_at                        AS created_at,
      identifier                        AS identifier,
      expandable                        AS expandable,
      advertiser_permission_restricted  AS advertiser_permission_restricted,
      _fivetran_deleted                 AS fivetran_deleted,
      _fivetran_synced                  AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed